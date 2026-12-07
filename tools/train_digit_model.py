"""
训练手写数字识别模型（MLP 784-128-10），导出给鸿蒙端侧推理使用。

用法：
    pip install numpy pillow
    python3 train_digit_model.py --mnist <mnist目录> --out ../entry/src/main/resources/rawfile/digit_model.bin

导出格式（float32 小端，按顺序拼接）：
    W1[784*128] (行主序: in x hidden), b1[128], W2[128*10] (hidden x out), b2[10]
"""
import argparse
import gzip
import os
import struct

import numpy as np
from PIL import Image

HIDDEN = 128


def load_images(path):
    with gzip.open(path, 'rb') as f:
        _, n, r, c = struct.unpack('>IIII', f.read(16))
        return np.frombuffer(f.read(), dtype=np.uint8).reshape(n, r, c)


def load_labels(path):
    with gzip.open(path, 'rb') as f:
        struct.unpack('>II', f.read(8))
        return np.frombuffer(f.read(), dtype=np.uint8)


def recenter(img):
    """按质心把数字移到 28x28 中心，和 App 端预处理保持一致。"""
    a = img.astype(np.float32)
    s = a.sum()
    if s <= 0:
        return img
    ys, xs = np.mgrid[0:28, 0:28]
    cy = (a * ys).sum() / s
    cx = (a * xs).sum() / s
    dy = int(round(13.5 - cy))
    dx = int(round(13.5 - cx))
    return np.roll(np.roll(img, dy, axis=0), dx, axis=1)


def augment(img, rng):
    """随机旋转/缩放/错切 + 笔画粗细变化，模拟小朋友用手指写的数字。"""
    pil = Image.fromarray(img)
    angle = rng.uniform(-15, 15)
    scale = rng.uniform(0.8, 1.1)
    shear = rng.uniform(-0.25, 0.25)
    th = np.deg2rad(angle)
    cos, sin = np.cos(th) / scale, np.sin(th) / scale
    # 逆映射矩阵（输出坐标 -> 输入坐标），以中心为原点
    a, b = cos, sin + shear
    d, e = -sin, cos
    cx = cy = 14
    c = cx - a * cx - b * cy
    f = cy - d * cx - e * cy
    pil = pil.transform((28, 28), Image.AFFINE, (a, b, c, d, e, f), resample=Image.BILINEAR)
    r = rng.random()
    if r < 0.3:
        from PIL import ImageFilter
        pil = pil.filter(ImageFilter.MaxFilter(3))  # 变粗
    elif r < 0.45:
        from PIL import ImageFilter
        pil = pil.filter(ImageFilter.MinFilter(3)) if np.asarray(pil).max() > 0 else pil
    out = np.asarray(pil)
    if out.max() < 30:  # 变细过头导致消失，退回原图
        out = img
    return recenter(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--mnist', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--epochs', type=int, default=12)
    args = ap.parse_args()

    rng = np.random.default_rng(42)
    xtr = load_images(os.path.join(args.mnist, 'train-images-idx3-ubyte.gz'))
    ytr = load_labels(os.path.join(args.mnist, 'train-labels-idx1-ubyte.gz'))
    xte = load_images(os.path.join(args.mnist, 't10k-images-idx3-ubyte.gz'))
    yte = load_labels(os.path.join(args.mnist, 't10k-labels-idx1-ubyte.gz'))

    print('augmenting...')
    aug = np.stack([augment(im, rng) for im in xtr])
    X = np.concatenate([xtr, aug]).reshape(-1, 784).astype(np.float32) / 255.0
    Y = np.concatenate([ytr, ytr]).astype(np.int64)
    Xte = xte.reshape(-1, 784).astype(np.float32) / 255.0

    W1 = (rng.standard_normal((784, HIDDEN)) * np.sqrt(2 / 784)).astype(np.float32)
    b1 = np.zeros(HIDDEN, np.float32)
    W2 = (rng.standard_normal((HIDDEN, 10)) * np.sqrt(2 / HIDDEN)).astype(np.float32)
    b2 = np.zeros(10, np.float32)
    params = [W1, b1, W2, b2]
    m = [np.zeros_like(p) for p in params]
    v = [np.zeros_like(p) for p in params]
    lr, beta1, beta2, eps, t = 1e-3, 0.9, 0.999, 1e-8, 0
    bs = 128

    def forward(x):
        h = np.maximum(0, x @ W1 + b1)
        return h, h @ W2 + b2

    for ep in range(args.epochs):
        idx = rng.permutation(len(X))
        for i in range(0, len(X), bs):
            j = idx[i:i + bs]
            x, y = X[j], Y[j]
            h, z = forward(x)
            z = z - z.max(1, keepdims=True)
            p = np.exp(z)
            p /= p.sum(1, keepdims=True)
            p[np.arange(len(y)), y] -= 1
            dz = p / len(y)
            gW2 = h.T @ dz
            gb2 = dz.sum(0)
            dh = (dz @ W2.T) * (h > 0)
            gW1 = x.T @ dh
            gb1 = dh.sum(0)
            grads = [gW1, gb1, gW2, gb2]
            t += 1
            for k, (pp, g) in enumerate(zip(params, grads)):
                m[k] = beta1 * m[k] + (1 - beta1) * g
                v[k] = beta2 * v[k] + (1 - beta2) * g * g
                mh = m[k] / (1 - beta1 ** t)
                vh = v[k] / (1 - beta2 ** t)
                pp -= (lr * mh / (np.sqrt(vh) + eps)).astype(np.float32)
        if ep == 7:
            lr *= 0.3
        acc = (forward(Xte)[1].argmax(1) == yte).mean()
        print(f'epoch {ep + 1}: test acc {acc:.4f}')

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    with open(args.out, 'wb') as f:
        for p in params:
            f.write(p.astype('<f4').tobytes())
    print('saved', args.out, os.path.getsize(args.out), 'bytes')


if __name__ == '__main__':
    main()
