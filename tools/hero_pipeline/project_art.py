# 把原画正面图投影到模型贴图上：正面朝向镜头且未被遮挡的部分直接取原画颜色，其余部分按拟合出的颜色变换校色。
# 用法：python -I project_art.py hero.glb art.jpg render_unlit_ortho.png align.json prim_index out_texture.png [ortho_size]
# 表情变体：环境变量 ART_VARIANTS=变体原画1.png:输出1.png,变体原画2.png:输出2.png（变体原画和主原画同尺寸、只改了五官），
# 用主原画算出的对齐和光流把变体原画投到同一张贴图上，得到只有五官不同的贴图（眨眼、眯眼用）
import sys, os, json, struct, numpy as np, cv2
from PIL import Image
GLB, ART, REND, ALN, PRIM, OUT = sys.argv[1:7]; OS = float(sys.argv[7]) if len(sys.argv) > 7 else 1.1
d = open(GLB, 'rb').read(); L = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + L]); b0 = 20 + L + 8
def acc(i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]; n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a['componentType']]
    return np.frombuffer(d, dt, a['count'] * n, b0 + bv.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], n)
p = j['meshes'][0]['primitives'][int(PRIM)]
P = acc(p['attributes']['POSITION']).astype(float); N = acc(p['attributes']['NORMAL']).astype(float); UV = acc(p['attributes']['TEXCOORD_0']).astype(float)
I = acc(p['indices']).reshape(-1, 3).astype(int)
mat = j['materials'][p['material']]; ti = mat['pbrMetallicRoughness']['baseColorTexture']['index']; im = j['images'][j['textures'][ti]['source']]
bv = j['bufferViews'][im['bufferView']]; import io
TEX = np.array(Image.open(io.BytesIO(d[b0 + bv.get('byteOffset', 0): b0 + bv.get('byteOffset', 0) + bv['byteLength']])).convert('RGB')).astype(np.float32)
TH, TW = TEX.shape[:2]
S = 1024
def scr(X): return np.stack([S / 2 + X[:, 0] / OS * S, S / 2 - (X[:, 1] - .5) / OS * S], 1)
SP = scr(P)
# 深度图（正交，z 越大越靠前）
depth = np.full((S, S), -9.0)
for t in I:
    q = SP[t]; z = P[t, 2]
    x0, x1 = int(max(0, np.floor(q[:, 0].min()))), int(min(S - 1, np.ceil(q[:, 0].max()))); y0, y1 = int(max(0, np.floor(q[:, 1].min()))), int(min(S - 1, np.ceil(q[:, 1].max())))
    if x1 < x0 or y1 < y0: continue
    yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1]; pts = np.stack([xx.ravel() + .5, yy.ravel() + .5], 1)
    T = np.array([[q[0, 0] - q[2, 0], q[1, 0] - q[2, 0]], [q[0, 1] - q[2, 1], q[1, 1] - q[2, 1]]])
    if abs(np.linalg.det(T)) < 1e-9: continue
    l = np.linalg.solve(T, (pts - q[2]).T).T; l3 = 1 - l.sum(1); ok = (l[:, 0] >= -1e-3) & (l[:, 1] >= -1e-3) & (l3 >= -1e-3)
    if not ok.any(): continue
    zz = l[ok, 0] * z[0] + l[ok, 1] * z[1] + l3[ok] * z[2]
    px = pts[ok, 0].astype(int); py = pts[ok, 1].astype(int)
    np.maximum.at(depth, (py, px), zz)
# 原画对齐 + 稠密光流细化
al = json.load(open(ALN)); s, tx, ty = al['s'], al['tx'], al['ty']
A = np.array(Image.open(ART).convert('RGB')).astype(np.float32)
R = np.array(Image.open(REND).convert('RGB')).astype(np.float32)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
warp = cv2.remap(A, xx * s + tx, yy * s + ty, cv2.INTER_LINEAR)
g1 = cv2.cvtColor(R.astype(np.uint8), cv2.COLOR_RGB2GRAY); g2 = cv2.cvtColor(warp.astype(np.uint8), cv2.COLOR_RGB2GRAY)
if os.environ.get('GUIDE', '') == 'regions':
    # 按大色块对齐而不是按细节对齐：模型的表情和原画不一样时（例如眼睛、嘴），细节对齐会把原画的五官扭成模型的样子。
    # 把两张图都归到原画的 8 种主色，再用大核中值滤波抹掉眼睛嘴巴这种小块，只留兜帽、头发、脸、衣服的边界来对齐
    bgm = (R[..., 1] > 200) & (R[..., 0] < 60) & (R[..., 2] < 60)
    samp = warp[(warp.min(2) < 235)].reshape(-1, 3).astype(np.float32)
    samp = samp[np.random.default_rng(0).choice(len(samp), min(40000, len(samp)), replace=False)]
    _, _, cent = cv2.kmeans(samp, 8, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5), 3, cv2.KMEANS_PP_CENTERS)
    lum = cent @ np.array([0.299, 0.587, 0.114]); order = np.argsort(np.argsort(lum))
    def lab(img, bg):
        dd = ((img.reshape(-1, 1, 3) - cent[None]) ** 2).sum(2); l = order[dd.argmin(1)].reshape(img.shape[:2]).astype(np.uint8) * 28 + 20
        l[bg] = 255; return cv2.medianBlur(l, int(os.environ.get('GUIDE_K', '31')))
    g1 = lab(R, bgm); g2 = lab(warp, warp.min(2) >= 235)
    cv2.imwrite(OUT.replace('.png', '_guide.png'), np.concatenate([g1, g2], 1))
dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
flow = dis.calc(g1, g2, None)
flow = cv2.GaussianBlur(flow, (0, 0), float(os.environ.get('FLOW_BLUR', '6')))
if os.environ.get('FLOW_ZERO_BOX'):
    # 脸部这类原画和模型本来就对得上的地方不用光流（光流会把五官扭变形），框内光流羽化归零（渲染图坐标 x0,y0,x1,y1）
    bx = [int(v) for v in os.environ['FLOW_ZERO_BOX'].split(',')]
    zm = np.zeros((S, S), np.float32); zm[bx[1]:bx[3], bx[0]:bx[2]] = 1; zm = cv2.GaussianBlur(zm, (0, 0), 12)
    flow = flow * (1 - zm[..., None])
print('flow px median', float(np.median(np.linalg.norm(flow, axis=2))), 'p95', float(np.percentile(np.linalg.norm(flow, axis=2), 95)))
mapx = (xx + flow[..., 0]) * s + tx; mapy = (yy + flow[..., 1]) * s + ty
ART_ON_R = cv2.remap(A, mapx, mapy, cv2.INTER_LINEAR)
# 原画前景：从四边灌水找出白色背景（眼白这类封闭的白色不算背景）
bgw = (A.min(2) >= 235).astype(np.uint8); n_, lab_, st_, _ = cv2.connectedComponentsWithStats(bgw, connectivity=4)
edge = set(lab_[0, :]) | set(lab_[-1, :]) | set(lab_[:, 0]) | set(lab_[:, -1]); edge.discard(0)
am = (~np.isin(lab_, list(edge))).astype(np.uint8); am[bgw == 0] = 1; am = cv2.erode(am, np.ones((9, 9), np.uint8))
AM_ON_R = cv2.remap(am.astype(np.float32), mapx, mapy, cv2.INTER_LINEAR)
Image.fromarray(ART_ON_R.astype(np.uint8)).save(OUT.replace('.png', '_art_on_render.png'))
FW = None
if os.environ.get('FULL_W_BOX'):
    bx = [int(v) for v in os.environ['FULL_W_BOX'].split(',')]
    FW = np.zeros((S, S), np.float32); FW[bx[1]:bx[3], bx[0]:bx[2]] = 1; FW = cv2.GaussianBlur(FW, (0, 0), 6)
# 逐贴图像素：在 UV 空间光栅化三角形
OUTT = TEX.copy(); W = np.zeros((TH, TW), np.float32); ARTC = np.zeros_like(TEX); SPM = np.zeros((TH, TW, 2), np.float32)
for t in I:
    u = UV[t] * [TW, TH]
    x0, x1 = int(max(0, np.floor(u[:, 0].min()))), int(min(TW - 1, np.ceil(u[:, 0].max()))); y0, y1 = int(max(0, np.floor(u[:, 1].min()))), int(min(TH - 1, np.ceil(u[:, 1].max())))
    if x1 < x0 or y1 < y0: continue
    gy, gx = np.mgrid[y0:y1 + 1, x0:x1 + 1]; pts = np.stack([gx.ravel() + .5, gy.ravel() + .5], 1)
    T = np.array([[u[0, 0] - u[2, 0], u[1, 0] - u[2, 0]], [u[0, 1] - u[2, 1], u[1, 1] - u[2, 1]]])
    if abs(np.linalg.det(T)) < 1e-12: continue
    l = np.linalg.solve(T, (pts - u[2]).T).T; l3 = 1 - l.sum(1); ok = (l[:, 0] >= -0.02) & (l[:, 1] >= -0.02) & (l3 >= -0.02)
    if not ok.any(): continue
    lw = np.stack([l[ok, 0], l[ok, 1], l3[ok]], 1)
    X = lw @ P[t]; Nn = lw @ N[t]; Nn /= np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9
    sp = scr(X); ix = np.clip(sp[:, 0].astype(int), 0, S - 1); iy = np.clip(sp[:, 1].astype(int), 0, S - 1)
    vis = (X[:, 2] >= depth[iy, ix] - 0.006) * np.clip(AM_ON_R[iy, ix], 0, 1)
    face = Nn[:, 2]; w = np.clip((face - 0.25) / 0.35, 0, 1); w = w * w * (3 - 2 * w) * vis
    if FW is not None:
        # 脸部框内只要看得见就全用原画（侧面弧度处也不混回模型自带的五官）
        fb = FW[iy, ix]; w = np.maximum(w, np.clip((face - 0.02) / 0.15, 0, 1) * vis * fb)
    c = cv2.remap(ART_ON_R, sp[:, 0:1].astype(np.float32) - .5, sp[:, 1:2].astype(np.float32) - .5, cv2.INTER_LINEAR).reshape(-1, 3)
    px = pts[ok, 0].astype(int); py = pts[ok, 1].astype(int)
    better = w > W[py, px]
    W[py[better], px[better]] = w[better]; ARTC[py[better], px[better]] = c[better]; SPM[py[better], px[better]] = sp[better] - .5
print('texels covered', int((W > 0.5).sum()), 'of', TH * TW)
# 颜色变换：在 W>0.9 的像素上拟合 原贴图 -> 原画 的 3x3+偏移（线性空间）
def lin(x): x = x / 255.0; return np.where(x <= 0.04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055) * 255
m = W > 0.9
X1 = np.c_[lin(TEX[m]), np.ones(m.sum())]; Y1 = lin(ARTC[m])
M, *_ = np.linalg.lstsq(X1, Y1, rcond=None)
print('color matrix\n', M.round(3))
G = srgb(np.c_[lin(TEX.reshape(-1, 3)), np.ones(TH * TW)] @ M).reshape(TH, TW, 3)
def finish(ARTC, out):
    cov = (W > 0).astype(np.float32)
    num = cv2.GaussianBlur(ARTC * cov[..., None], (0, 0), 2.0); den = cv2.GaussianBlur(cov, (0, 0), 2.0)
    fill = num / np.maximum(den, 1e-4)[..., None]
    ARTC = np.where(cov[..., None] > 0, ARTC, fill)
    Wg = np.maximum(W, cv2.dilate(W, np.ones((7, 7), np.uint8)) * (cov == 0))
    OUTT = G * (1 - Wg[..., None]) + ARTC * Wg[..., None]
    Image.fromarray(np.clip(OUTT, 0, 255).astype(np.uint8)).save(out)
# UV 岛边缘外扩几个像素（贴图采样会取到岛外的像素，不扩会出现细线）
finish(ARTC, OUT)
for pair in [v for v in os.environ.get('ART_VARIANTS', '').split(',') if v]:
    va, vo = pair.split(':')
    AV = np.array(Image.open(va).convert('RGB')).astype(np.float32)
    AVR = cv2.remap(AV, mapx, mapy, cv2.INTER_LINEAR)
    AC = cv2.remap(AVR, SPM[..., 0], SPM[..., 1], cv2.INTER_LINEAR)
    AC = np.where((W > 0)[..., None], AC, 0)
    finish(AC, vo); print('variant saved', vo)
Image.fromarray((W * 255).astype(np.uint8)).save(OUT.replace('.png', '_mask.png'))
print('saved', OUT)
