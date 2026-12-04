"""Gera os sprites do Wukong a partir da folha de animação (wukong_animacoes.webp).

A folha é pixel art ampliada (~3,9 px de imagem por pixel do desenho) com
22 quadros em 5 linhas:
    linha 1: parado (2 de frente, 2 de lado)
    linha 2: corrida antiga, sempre com a mesma perna à frente (não usada)
    linha 3: pulo: agacha, impulso, no alto, caindo
    linha 4: aterrissagem: agachado, levantando
    linha 5: corrida com as pernas alternando (6)

Este script:
1. encontra a grade de pixels e reduz a imagem ao tamanho original;
2. tira o fundo cinza e junta os tons quase iguais que a compressão criou
   numa paleta limpa;
3. separa os 16 quadros e os alinha: dentro de cada linha, mantém a
   posição que o quadro tem na folha (o balanço desenhado); entre linhas,
   alinha o quadril (centro da calça) e os pés na linha do chão;
4. monta as animações do jogo (as que a folha não tem, pulo duplo e morte,
   são feitas girando quadros dela em 90°, sem redesenhar pixels);
5. grava em assets/sprites/player/:
   - wukong_sheet.png      quadros 44x44, uma linha por animação
   - wukong_frames.tres    SpriteFrames do Godot
   - wukong_referencia.png a folha original em tamanho de pixel art

No jogo o sprite aparece em escala 2x (ver scenes/player/player.tscn).

Uso (na raiz do projeto, precisa de numpy, pillow e scipy):
    python3 tools/sprites/gerar_wukong.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

RAIZ = Path(__file__).resolve().parents[2]
ORIGINAL = Path(__file__).with_name("wukong_animacoes.webp")
SAIDA = RAIZ / "assets" / "sprites" / "player"
RES_PATH = "res://assets/sprites/player/wukong_sheet.png"

C = 44            # quadro quadrado (a cambalhota gira sem cortar)
FEET_ROW = 42     # linha dos pés dentro do quadro
HIP_X = 22        # coluna do quadril (centro do quadro: o espelhamento não desloca o corpo)

# Animações do jogo: (linha, quadro) na folha, quadros por segundo, repete?
ANIMACOES = {
    "idle": ([(0, 1), (0, 2)], 3.0, True),
    "run": ([(4, i) for i in range(6)], 12.0, True),   # linha 5: pernas alternando
    "jump": ([(2, 0), (2, 1), (2, 2)], 15.0, False),
    "fall": ([(2, 3)], 1.0, False),
    "land": ([(3, 0), (3, 1)], 12.0, False),
    "idle_front": ([(0, 0), (0, 3)], 3.0, True),   # de frente; não usada no jogo
}
GIRO_PULO_DUPLO = (2, 2)   # quadro "no alto" girado em 90° = cambalhota
DEITADO = (0, 1)           # quadro parado de lado girado = morte
ORDEM = ["idle", "run", "jump", "fall", "land", "double_jump", "dead", "idle_front"]


# ---------------------------------------------------------------------------
# 1. Grade de pixels
# ---------------------------------------------------------------------------
def periodo(perfil, lo=3.0, hi=14.0):
    """Período da grade: o pico do espectro das bordas (a frequência fundamental)."""
    p = perfil - perfil.mean()
    k = np.arange(len(p))
    Ts = np.arange(lo, hi, 0.005)
    mags = [np.abs((p * np.exp(-2j * np.pi * k / T)).sum()) for T in Ts]
    return Ts[int(np.argmax(mags))]


def fase(perfil, T):
    """Deslocamento da grade que põe as bordas de cor em cima das linhas."""
    pos = np.arange(len(perfil)) + 0.5
    melhor = (-1e9, 0.0)
    for f in np.arange(0, T, 0.05):
        d = ((pos - f) / T) % 1.0
        d = np.minimum(d, 1 - d) * T
        s = perfil[d < max(0.6, T * 0.08)].mean() - perfil[d > T * 0.25].mean()
        if s > melhor[0]:
            melhor = (s, f)
    return melhor[1]


def reduzir(img):
    gx = np.abs(np.diff(img, axis=1)).sum(-1).sum(0)
    gy = np.abs(np.diff(img, axis=0)).sum(-1).sum(1)
    tx, ty = periodo(gx), periodo(gy)
    fx, fy = fase(gx, tx), fase(gy, ty)
    h, w, _ = img.shape
    xs = [x for x in (fx + i * tx for i in range(-1, int(w / tx) + 2)) if x + tx > 0 and x < w]
    ys = [y for y in (fy + j * ty for j in range(-1, int(h / ty) + 2)) if y + ty > 0 and y < h]
    cel = np.full((len(ys), len(xs), 3), np.nan)
    for j, y in enumerate(ys):
        ya, yb = max(int(round(y + ty * 0.3)), 0), min(int(round(y + ty * 0.7)), h)
        for i, x in enumerate(xs):
            xa, xb = max(int(round(x + tx * 0.3)), 0), min(int(round(x + tx * 0.7)), w)
            bloco = img[ya:max(yb, ya + 1), xa:max(xb, xa + 1)].reshape(-1, 3)
            if len(bloco):
                cel[j, i] = np.median(bloco, 0)
    print(f"grade: {tx:.3f} x {ty:.3f} px por pixel do desenho")
    # a primeira/última linha e coluna caem (em parte) fora da imagem
    return cel[1:-1, 1:-1]


# ---------------------------------------------------------------------------
# 2. Fundo, contorno e paleta
# ---------------------------------------------------------------------------
def tirar_fundo(cel):
    lum = cel.mean(-1)
    sat = cel.max(-1) - cel.min(-1)
    cor_fundo = np.nanmedian(lum[:2])                 # as linhas de cima são só fundo
    fundo = (np.abs(lum - cor_fundo) < 14) & (sat < 16) | np.isnan(lum)
    rgba = np.zeros(cel.shape[:2] + (4,), np.uint8)
    rgba[..., :3] = np.clip(np.nan_to_num(cel, nan=cor_fundo), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.where(fundo, 0, 255)
    return rgba


def limpar_contorno(rgba):
    """Remove o halo cinza (borda misturada com o fundo); mantém brilhos coloridos."""
    rgb = rgba[..., :3].astype(int)
    lum = rgb.mean(-1)
    sat = rgb.max(-1) - rgb.min(-1)
    vivo = rgba[..., 3] > 0
    cruz = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]])
    for _ in range(4):
        borda = vivo & ~ndimage.binary_erosion(vivo, structure=cruz, border_value=0)
        matar = borda & (sat < 28) & (lum >= 95)
        if not matar.any():
            break
        vivo &= ~matar
    out = rgba.copy()
    out[~vivo] = 0
    return out


def unificar_cores(rgba, dist=14):
    """A compressão espalha cada cor do desenho em vários tons quase iguais.
    Junta os tons a até `dist` níveis da cor mais comum do grupo."""
    vivo = rgba[..., 3] > 0
    px = rgba[vivo][:, :3].astype(int)
    cores, inv, cont = np.unique(px, axis=0, return_inverse=True, return_counts=True)
    grupo = np.full(len(cores), -1)
    ancoras = []
    for i in np.argsort(-cont):
        for g, a in enumerate(ancoras):
            if np.abs(cores[a] - cores[i]).max() <= dist:
                grupo[i] = g
                break
        else:
            grupo[i] = len(ancoras)
            ancoras.append(i)
    paleta = np.zeros((len(ancoras), 3))
    for g in range(len(ancoras)):
        membros = grupo == g
        paleta[g] = (cores[membros] * cont[membros, None]).sum(0) / cont[membros].sum()
    out = rgba.copy()
    out[vivo, :3] = np.round(paleta[grupo[inv.ravel()]]).astype(np.uint8)
    print(f"cores: {len(cores)} tons -> paleta de {len(ancoras)}")
    return out


# ---------------------------------------------------------------------------
# 3. Quadros: separar, alinhar
# ---------------------------------------------------------------------------
def separar_quadros(rgba):
    """Lista de linhas; cada linha é uma lista de quadros (esquerda -> direita)."""
    vivo = rgba[..., 3] > 0
    lab, n = ndimage.label(vivo, structure=np.ones((3, 3)))
    tam = ndimage.sum(vivo, lab, range(1, n + 1))
    objs = ndimage.find_objects(lab)
    quadros = []
    for k in range(n):
        if tam[k] < 0.2 * tam.max():
            continue
        sl = objs[k]
        img = rgba[sl].copy()
        img[lab[sl] != k + 1] = 0
        quadros.append({"img": img, "x": sl[1].start, "y": sl[0].start,
                        "base": sl[0].stop - 1, "cy": (sl[0].start + sl[0].stop) / 2})
    quadros.sort(key=lambda q: q["cy"])
    linhas = []
    for q in quadros:                                  # agrupa por altura
        if linhas and abs(q["cy"] - np.mean([o["cy"] for o in linhas[-1]])) < 12:
            linhas[-1].append(q)
        else:
            linhas.append([q])
    for linha in linhas:
        linha.sort(key=lambda q: q["x"])
    return linhas


def quadril(img):
    """Centro (x) da calça azul-marinho: o 'quadril' do personagem."""
    a = img.astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    calca = (a[..., 3] > 0) & (b > r + 12) & (b > g + 8) & (b > 45) & (r < 90)
    xs = np.where(calca)[1]
    return xs.mean() if len(xs) else img.shape[1] / 2


def alinhar(linhas):
    """Põe cada quadro num quadro CxC: pés em FEET_ROW e quadril em HIP_X."""
    passos = [b["x"] - a["x"] for linha in linhas for a, b in zip(linha, linha[1:])]
    passo = float(np.median(passos))                   # largura da célula na folha
    saida = []
    for linha in linhas:
        base = max(q["base"] for q in linha)           # chão da linha
        x0 = linha[0]["x"]
        rel = [q["x"] - (x0 + round((q["x"] - x0) / passo) * passo) for q in linha]
        quadris = [r + quadril(q["img"]) for r, q in zip(rel, linha)]
        desloc = HIP_X - round(float(np.mean(quadris)))
        prontos = []
        for r, q in zip(rel, linha):
            can = np.zeros((C, C, 4), np.uint8)
            h, w = q["img"].shape[:2]
            cx = int(round(r)) + desloc
            cy = FEET_ROW - (base - q["y"])
            ys, xs = slice(max(cy, 0), min(cy + h, C)), slice(max(cx, 0), min(cx + w, C))
            src = q["img"][ys.start - cy:ys.stop - cy, xs.start - cx:xs.stop - cx]
            if src.shape[:2] != (h, w):
                raise SystemExit("quadro não cabe em %dx%d: aumente C" % (C, C))
            can[ys, xs] = src
            prontos.append(can)
        saida.append(prontos)
    return saida


# ---------------------------------------------------------------------------
# 4. Animações e saída
# ---------------------------------------------------------------------------
def montar_animacoes(q):
    anims = {nome: ([q[r][c] for r, c in quadros], fps, loop)
             for nome, (quadros, fps, loop) in ANIMACOES.items()}
    giro = q[GIRO_PULO_DUPLO[0]][GIRO_PULO_DUPLO[1]]
    anims["double_jump"] = ([np.rot90(giro, k=-r).copy() for r in range(4)], 16.0, False)
    # morte: deitado de costas no chão (o desenho girado 90°)
    pose = q[DEITADO[0]][DEITADO[1]]
    ys, xs = np.where(pose[..., 3] > 0)
    deitado = np.rot90(pose[ys.min():ys.max() + 1, xs.min():xs.max() + 1], k=1)
    dh, dw = deitado.shape[:2]
    morto = np.zeros((C, C, 4), np.uint8)
    morto[FEET_ROW + 1 - dh:FEET_ROW + 1, HIP_X - dw // 2:HIP_X - dw // 2 + dw] = deitado
    anims["dead"] = ([morto], 1.0, False)
    return anims


def gravar(anims, referencia):
    SAIDA.mkdir(parents=True, exist_ok=True)
    cols = max(len(anims[n][0]) for n in ORDEM)
    folha = np.zeros((C * len(ORDEM), C * cols, 4), np.uint8)
    for r, nome in enumerate(ORDEM):
        for c, q in enumerate(anims[nome][0]):
            folha[r * C:(r + 1) * C, c * C:(c + 1) * C] = q
    Image.fromarray(folha).save(SAIDA / "wukong_sheet.png")
    Image.fromarray(referencia).save(SAIDA / "wukong_referencia.png")

    subs, blocos = [], []
    for r, nome in enumerate(ORDEM):
        quadros, fps, loop = anims[nome]
        refs = []
        for c in range(len(quadros)):
            sid = f"AtlasTexture_{nome}_{c}"
            subs.append(f'[sub_resource type="AtlasTexture" id="{sid}"]\n'
                        f'atlas = ExtResource("1_sheet")\n'
                        f'region = Rect2({c * C}, {r * C}, {C}, {C})\n')
            refs.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % sid)
        blocos.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}'
                      % (", ".join(refs), "true" if loop else "false", nome, fps))
    tres = (f'[gd_resource type="SpriteFrames" load_steps={len(subs) + 2} format=3]\n\n'
            f'[ext_resource type="Texture2D" path="{RES_PATH}" id="1_sheet"]\n\n'
            + "\n".join(subs)
            + "\n[resource]\nanimations = [" + ", ".join(blocos) + "]\n")
    (SAIDA / "wukong_frames.tres").write_text(tres, encoding="utf-8")


def main():
    img = np.asarray(Image.open(ORIGINAL).convert("RGB")).astype(float)
    nativa = unificar_cores(limpar_contorno(tirar_fundo(reduzir(img))))
    linhas = separar_quadros(nativa)
    print("quadros por linha:", [len(linha) for linha in linhas])
    if [len(linha) for linha in linhas] != [4, 6, 4, 2, 6]:
        raise SystemExit("esperava linhas com 4, 6, 4, 2 e 6 quadros")
    anims = montar_animacoes(alinhar(linhas))
    ys, xs = np.where(nativa[..., 3] > 0)
    gravar(anims, nativa[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    print("gravado em", SAIDA.relative_to(RAIZ), "-", ", ".join(
        f"{n} ({len(anims[n][0])})" for n in ORDEM))


if __name__ == "__main__":
    main()
