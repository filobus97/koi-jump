#!/usr/bin/env python3
"""Paints the Koi Jump backdrop as ink-wash SVG files (original work, CC BY-SA 4.0).

    python3 tools/art/background/make_art.py <svg dir>
    node tools/render_art.js <svg dir> <png dir> --scale 2
    python3 tools/art/background/make_art.py --shrink <png dir> assets/art/background

Painting at twice the size and shrinking keeps the brush edges smooth.

Every file is seeded by its name, so a run always gives the same pictures.
Per biome: <biome>_sky (opaque wash), <biome>_vista (large painting that
stays on screen) and <biome>_a, _b, _c (props placed by background.gd).
wall_*.svg are the side walls; they repeat vertically without a seam.
"""
import math
import os
import random
import sys
import zlib

W, H = 720, 1280


# --- Basics ------------------------------------------------------------------

def mix(a, b, t):
	pa = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
	pb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
	return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(pa, pb))


INK = "#23211f"
PAPER = "#efe6d2"
RED = "#c8322b"
GOLD = "#d9a441"
TEAL = "#2f8f8a"


def pts_path(points, close=False):
	d = "M" + " L".join("%.1f %.1f" % p for p in points)
	return d + (" Z" if close else "")


class Art:
	def __init__(self, name, w, h):
		self.name, self.w, self.h = name, w, h
		self.rng = random.Random(zlib.crc32(name.encode()))
		self.defs = []
		self.body = []
		self.n = 0
		self._filters()

	def _filters(self):
		region = 'filterUnits="userSpaceOnUse" x="-200" y="-200" width="%d" height="%d"' % (
			self.w + 400, self.h + 400)
		seed = self.rng.randrange(999)

		def displace(fid, freq, octaves, scale, blur=0.0):
			b = '<feGaussianBlur stdDeviation="%s"/>' % blur if blur else ""
			self.defs.append(
				'<filter id="%s" %s color-interpolation-filters="sRGB">'
				'<feTurbulence type="fractalNoise" baseFrequency="%s" numOctaves="%d" seed="%d" result="n"/>'
				'<feDisplacementMap in="SourceGraphic" in2="n" scale="%s" xChannelSelector="R" yChannelSelector="G"/>'
				'%s</filter>' % (fid, region, freq, octaves, seed, scale, b))

		displace("ink", 0.05, 3, 7)
		displace("rough", 0.025, 4, 22)
		displace("bleed", 0.012, 4, 60, 1.5)
		# Watercolour: ragged edge and uneven pigment.
		for fid, freq, scale in (("wash", 0.011, 34), ("cloudy", 0.006, 90)):
			self.defs.append(
				'<filter id="%s" %s color-interpolation-filters="sRGB">'
				'<feTurbulence type="fractalNoise" baseFrequency="%s" numOctaves="4" seed="%d" result="n"/>'
				'<feDisplacementMap in="SourceGraphic" in2="n" scale="%d" xChannelSelector="R" yChannelSelector="G" result="d"/>'
				'<feTurbulence type="fractalNoise" baseFrequency="%s" numOctaves="3" seed="%d" result="m"/>'
				'<feColorMatrix in="m" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  1.3 0 0 0 0.05" result="ma"/>'
				'<feComposite in="d" in2="ma" operator="in" result="p"/>'
				'<feComponentTransfer in="d" result="h"><feFuncA type="linear" slope="0.65"/></feComponentTransfer>'
				'<feMerge><feMergeNode in="h"/><feMergeNode in="p"/></feMerge>'
				'</filter>' % (fid, region, freq, seed, scale, freq * 2.3, seed + 5))
		for b in (2, 6, 14, 30, 60):
			self.defs.append('<filter id="b%d" %s><feGaussianBlur stdDeviation="%d"/></filter>' % (b, region, b))

	def uid(self):
		self.n += 1
		return "g%d" % self.n

	def lin(self, stops, x1=0, y1=0, x2=0, y2=1, user=False):
		gid = self.uid()
		u = ' gradientUnits="userSpaceOnUse"' if user else ""
		s = "".join('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % st for st in stops)
		self.defs.append('<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s"%s>%s</linearGradient>'
						 % (gid, x1, y1, x2, y2, u, s))
		return "url(#%s)" % gid

	def rad(self, stops, cx=0.5, cy=0.5, r=0.5, fx=None, fy=None):
		gid = self.uid()
		s = "".join('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % st for st in stops)
		self.defs.append('<radialGradient id="%s" cx="%s" cy="%s" r="%s" fx="%s" fy="%s">%s</radialGradient>'
						 % (gid, cx, cy, r, cx if fx is None else fx, cy if fy is None else fy, s))
		return "url(#%s)" % gid

	def add(self, s):
		self.body.append(s)

	def group(self, inner_fn, attrs=""):
		self.add("<g %s>" % attrs)
		inner_fn()
		self.add("</g>")

	def path(self, d, fill="none", op=1.0, filt=None, extra=""):
		f = ' filter="url(#%s)"' % filt if filt else ""
		self.add('<path d="%s" fill="%s" opacity="%.3f"%s %s/>' % (d, fill, op, f, extra))

	def ellipse(self, cx, cy, rx, ry, fill, op=1.0, filt=None, rot=0, extra=""):
		f = ' filter="url(#%s)"' % filt if filt else ""
		t = ' transform="rotate(%.1f %.1f %.1f)"' % (rot, cx, cy) if rot else ""
		self.add('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity="%.3f"%s%s %s/>'
				 % (cx, cy, rx, ry, fill, op, f, t, extra))

	def rect(self, x, y, w, h, fill, op=1.0, filt=None):
		self.path("M%d %d h%d v%d h%d Z" % (x, y, w, h, -w), fill, op, filt)

	def brush(self, points, width, color=INK, op=1.0, taper=(0.15, 0.1), filt="ink", jitter=0.25):
		"""A brush stroke: a filled shape of varying width along a smooth line."""
		line = smooth(points)
		n = len(line)
		left, right = [], []
		phase = self.rng.random() * 6.28
		for i, (x, y) in enumerate(line):
			t = i / max(n - 1, 1)
			a = line[min(i + 1, n - 1)]
			b = line[max(i - 1, 0)]
			dx, dy = a[0] - b[0], a[1] - b[1]
			d = math.hypot(dx, dy) or 1
			grow = min(1.0, (t + 0.02) / max(taper[0], 0.001))
			fall = min(1.0, (1.02 - t) / max(taper[1], 0.001))
			wob = 1 + jitter * math.sin(t * 11 + phase) + jitter * 0.6 * math.sin(t * 29 + phase * 2)
			half = width * 0.5 * grow ** 0.6 * fall * wob
			nx, ny = -dy / d * half, dx / d * half
			left.append((x + nx, y + ny))
			right.append((x - nx, y - ny))
		self.path(pts_path(left + right[::-1], True), color, op, filt)

	def dot(self, x, y, r, color, op=1.0):
		self.add('<circle cx="%.1f" cy="%.1f" r="%.2f" fill="%s" opacity="%.3f"/>' % (x, y, r, color, op))

	def glow(self, x, y, r, color, op=1.0, ry=None, rot=0):
		fill = self.rad([(0, color, 1), (0.35, color, 0.55), (1, color, 0)])
		self.ellipse(x, y, r, ry or r, fill, op, None, rot)

	def stars(self, count, color="#f7f1e6", y0=0, y1=None, big=0.04):
		r = self.rng
		y1 = self.h if y1 is None else y1
		for _ in range(count):
			x, y = r.random() * self.w, r.uniform(y0, y1)
			if r.random() < big:
				self.glow(x, y, r.uniform(5, 9), color, 0.45)
				self.dot(x, y, r.uniform(1.6, 2.4), color, 0.95)
			else:
				self.dot(x, y, r.uniform(0.5, 1.4), color, r.uniform(0.25, 0.85))

	def grain(self, op=0.10, color_rows="0.35 0.30 0.24", freq=0.75):
		"""Paper fibres over an opaque wash."""
		r, g, b = color_rows.split()
		fid = self.uid()
		self.defs.append(
			'<filter id="%s" x="0" y="0" width="100%%" height="100%%">'
			'<feTurbulence type="fractalNoise" baseFrequency="%s" numOctaves="2" seed="7"/>'
			'<feColorMatrix type="matrix" values="0 0 0 0 %s  0 0 0 0 %s  0 0 0 0 %s  2.6 0 0 0 -1.1"/></filter>'
			% (fid, freq, r, g, b))
		self.add('<rect width="100%%" height="100%%" filter="url(#%s)" opacity="%s"/>' % (fid, op))

	def fade(self, y0, y1, flip=False):
		"""Lets everything painted so far run out between y0 and y1."""
		a, b = (y1, y0) if flip else (y0, y1)
		grad = self.lin([(0, "#ffffff", 1), (1, "#000000", 1)], 0, a, 0, b, True)
		mask = self.uid()
		self.defs.append('<mask id="%s" maskUnits="userSpaceOnUse" x="-200" y="-200" width="%d" height="%d">'
						 '<rect x="-200" y="-200" width="%d" height="%d" fill="%s"/></mask>'
						 % (mask, self.w + 400, self.h + 400, self.w + 400, self.h + 400, grad))
		self.body = ['<g mask="url(#%s)">' % mask] + self.body + ["</g>"]

	def veil(self, color, op, top):
		"""Mist over the middle of the column, so that platforms stand out."""
		grad = self.lin([(0, color, 0), (0.32, color, 1), (0.68, color, 1), (1, color, 0)], 0, 0, 1, 0)
		self.add('<rect x="60" y="%d" width="600" height="%d" fill="%s" opacity="%s" filter="url(#b60)"/>'
				 % (top, H + 100 - top, grad, op))

	def svg(self):
		return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
				'<defs>%s</defs>%s</svg>' % (self.w, self.h, self.w, self.h, "".join(self.defs), "".join(self.body)))


def smooth(points, steps=10):
	"""Catmull-Rom line through the points."""
	if len(points) < 3:
		a, b = points[0], points[-1]
		return [(a[0] + (b[0] - a[0]) * i / steps, a[1] + (b[1] - a[1]) * i / steps) for i in range(steps + 1)]
	out = []
	p = [points[0]] + list(points) + [points[-1]]
	for i in range(1, len(p) - 2):
		for s in range(steps):
			t = s / steps
			out.append(tuple(0.5 * (2 * p[i][k] + (-p[i - 1][k] + p[i + 1][k]) * t
					+ (2 * p[i - 1][k] - 5 * p[i][k] + 4 * p[i + 1][k] - p[i + 2][k]) * t * t
					+ (-p[i - 1][k] + 3 * p[i][k] - 3 * p[i + 1][k] + p[i + 2][k]) * t ** 3) for k in (0, 1)))
	out.append(points[-1])
	return out


# --- Painted things ----------------------------------------------------------

def ridge_points(a, x0, x1, peaks, base, rough=14):
	"""A mountain ridge: peaks is a list of (x, y)."""
	pts = [(x0, base)] + list(peaks) + [(x1, base)]
	out = []
	for (ax, ay), (bx, by) in zip(pts, pts[1:]):
		n = max(2, int(math.hypot(bx - ax, by - ay) / 22))
		for i in range(n):
			t = i / n
			j = a.rng.uniform(-rough, rough) if i else 0
			out.append((ax + (bx - ax) * t + j * 0.5, ay + (by - ay) * t + j))
	out.append(pts[-1])
	return out


def mountain(a, ridge, color, op, bottom, contour=0.0, cun=0):
	"""A washed mountain that runs out into mist at `bottom`."""
	top = min(y for _, y in ridge)
	fill = a.lin([(0, color, 1), (0.45, color, 0.75), (1, color, 0)], 0, top, 0, bottom, True)
	poly = ridge + [(ridge[-1][0], bottom), (ridge[0][0], bottom)]
	a.path(pts_path(poly, True), fill, op, "wash")
	# Texture strokes running down from the ridge.
	for _ in range(cun):
		i = a.rng.randrange(1, len(ridge) - 1)
		x, y = ridge[i]
		y += a.rng.uniform(6, 60)
		ln = a.rng.uniform(24, 90)
		lean = a.rng.uniform(-0.7, 0.7)
		a.brush([(x, y), (x + lean * ln * 0.4, y + ln * 0.55), (x + lean * ln, y + ln)],
				a.rng.uniform(3, 9), mix(color, INK, 0.55), op * a.rng.uniform(0.25, 0.55),
				(0.1, 0.8), "rough")
	if contour > 0:
		step = max(1, len(ridge) // 4)
		for s in range(0, len(ridge) - 1, step):
			a.brush(ridge[s:s + step + 2], contour * a.rng.uniform(0.6, 1.4),
					mix(color, INK, 0.65), min(1.0, op * 1.1), (0.25, 0.35))


def pine(a, x, y, h, op=1.0, snow=False, lean=0.0, dark="#1f3a37"):
	r = a.rng
	top = (x + lean * h, y - h)
	a.brush([(x, y), (x + lean * h * 0.3, y - h * 0.5), top], h * 0.075, mix(dark, INK, 0.6), op, (0.01, 0.6))
	tiers = 6
	for t in range(tiers):
		f = t / tiers
		cy = y - h * (0.28 + 0.72 * f)
		cx = x + lean * h * (0.28 + 0.72 * f)
		half = h * (0.34 - 0.27 * f) * r.uniform(0.8, 1.15)
		for side in (-1, 1):
			tip = (cx + side * half, cy + h * 0.07 + r.uniform(-4, 4))
			a.brush([(cx, cy - h * 0.03), (cx + side * half * 0.55, cy), tip], h * 0.07 * (1.2 - f), dark,
					op * 0.92, (0.1, 0.7), "rough")
			for k in range(7):
				u = (k + 0.5) / 7
				bx = cx + side * half * u
				by = cy + h * 0.06 * u
				a.brush([(bx, by - 2), (bx + side * r.uniform(1, 6), by + r.uniform(5, 13) * h / 200)],
						max(1.5, h * 0.018), dark, op * r.uniform(0.6, 0.95), (0.1, 0.8))
			if snow:
				a.brush([(cx, cy - h * 0.05), (cx + side * half * 0.6, cy - h * 0.012), (tip[0], tip[1] - 6)],
						h * 0.028, "#f4f6f8", op, (0.2, 0.5), "rough")


def rock(a, cx, cy, rx, ry, color, op=1.0, snow=False):
	r = a.rng
	pts = []
	for i in range(11):
		an = math.tau * i / 11
		k = r.uniform(0.78, 1.12)
		yk = 0.55 if math.sin(an) > 0 else 1.0
		pts.append((cx + math.cos(an) * rx * k, cy + math.sin(an) * ry * k * yk))
	fill = a.lin([(0, mix(color, "#ffffff", 0.22), 1), (0.6, color, 1), (1, mix(color, INK, 0.45), 1)])
	a.path(pts_path(smooth(pts + [pts[0]], 4), True), fill, op, "ink")
	upper = [p for p in pts if p[1] < cy + 4]
	upper.sort()
	if len(upper) > 2:
		a.brush(upper, max(3.0, ry * 0.12), mix(color, INK, 0.7), op, (0.2, 0.3))
		if snow:
			a.brush([(x, y + ry * 0.1) for x, y in upper], ry * 0.3, "#f4f6f8", op, (0.15, 0.2), "rough")
	for _ in range(int(rx / 14)):
		x = cx + r.uniform(-0.7, 0.7) * rx
		y = cy + r.uniform(-0.45, 0.25) * ry
		a.brush([(x, y), (x + r.uniform(-8, 8), y + ry * r.uniform(0.25, 0.5))], r.uniform(2, 6),
				mix(color, INK, 0.6), op * 0.5, (0.1, 0.8), "rough")


def reeds(a, x, y, n, h, color="#4d6b45", op=1.0, heads=True):
	r = a.rng
	for i in range(n):
		bx = x + r.uniform(-46, 46)
		hh = h * r.uniform(0.55, 1.1)
		bend = r.uniform(-0.3, 0.45)
		tip = (bx + bend * hh, y - hh)
		a.brush([(bx, y), (bx + bend * hh * 0.25, y - hh * 0.55), tip], r.uniform(3.5, 7),
				mix(color, INK, r.uniform(0, 0.4)), op * r.uniform(0.7, 1), (0.02, 0.75))
		if heads and i % 3 == 0:
			a.brush([(bx + bend * hh * 0.5, y - hh * 0.9), (bx + bend * hh * 0.62, y - hh * 1.08)],
					10, "#6f4a2a", op, (0.3, 0.3))


def lily(a, cx, cy, rx, color="#5f9a6a", op=1.0):
	ry = rx * 0.34
	notch = a.rng.uniform(0.2, 2.9)
	pts = []
	for i in range(28):
		an = notch + 0.22 + (math.tau - 0.44) * i / 27
		pts.append((cx + math.cos(an) * rx, cy + math.sin(an) * ry))
	pts.append((cx, cy))
	a.path(pts_path(pts, True), color, op * 0.85, "ink")
	a.ellipse(cx - rx * 0.2, cy - ry * 0.2, rx * 0.55, ry * 0.5, mix(color, PAPER, 0.35), op * 0.6, "wash")
	a.brush(pts[:-1], rx * 0.05, mix(color, INK, 0.55), op, (0.2, 0.2))
	for i in range(3, 26, 5):
		a.brush([(cx, cy), pts[i]], rx * 0.025, mix(color, INK, 0.35), op * 0.6, (0.05, 0.8))


def blossom(a, cx, cy, s, op=1.0):
	for an, k in ((-2.3, 0.85), (-0.85, 0.85), (-1.9, 1.0), (-1.2, 1.0), (-1.57, 1.1)):
		tip = (cx + math.cos(an) * s * k, cy + math.sin(an) * s * k)
		a.brush([(cx, cy), tip], s * 0.34, "#e9a0a8", op, (0.6, 0.45))
		a.brush([((cx + tip[0]) / 2, (cy + tip[1]) / 2), tip], s * 0.09, "#c4606c", op, (0.3, 0.5))


def willow(a, x, y, spread, drop, op=1.0, color="#5f8a58", strands=46):
	"""Hanging strands of leaves below the point (x, y)."""
	r = a.rng
	for _ in range(strands):
		sx = x + r.uniform(-spread, spread)
		sy = y + r.uniform(-28, 24) + abs(sx - x) * 0.18
		ln = drop * r.uniform(0.35, 1.0)
		sway = r.uniform(-18, 34)
		line = [(x + (sx - x) * 0.4, y - 30), (sx, sy), (sx + sway * 0.4, sy + ln * 0.55), (sx + sway, sy + ln)]
		col = mix(color, r.choice([INK, "#c9d98a", color]), r.uniform(0.05, 0.4))
		a.brush(line, 1.8, col, op * 0.8, (0.05, 0.5))
		for p in smooth(line, 9)[9::2]:
			side = r.choice((-1, 1))
			a.brush([p, (p[0] + side * r.uniform(3, 8), p[1] + r.uniform(7, 15))], r.uniform(3, 5),
					col, op * r.uniform(0.55, 0.9), (0.3, 0.6), None)


def broadleaf(a, cx, cy, rx, ry, color, op=1.0):
	"""A round crown of leaf dabs."""
	r = a.rng
	a.ellipse(cx, cy, rx * 0.85, ry * 0.8, color, op * 0.45, "wash")
	for _ in range(int(rx * ry / 55)):
		an, d = r.random() * math.tau, math.sqrt(r.random())
		x, y = cx + math.cos(an) * d * rx, cy + math.sin(an) * d * ry
		c = mix(color, INK if y > cy else "#e9e3b0", r.uniform(0.05, 0.4))
		a.ellipse(x, y, r.uniform(5, 11), r.uniform(2.5, 5), c, op * r.uniform(0.5, 0.95), None,
				  r.uniform(-40, 40))


def water_lines(a, count, x0, x1, y0, y1, color, op, length=(30, 130)):
	r = a.rng
	for _ in range(count):
		y = r.uniform(y0, y1)
		depth = (y - y0) / max(y1 - y0, 1)
		ln = r.uniform(*length) * (0.35 + depth)
		x = r.uniform(x0, x1)
		a.brush([(x, y), (x + ln * 0.5, y + r.uniform(-2, 2)), (x + ln, y)], 1.2 + 3.4 * depth * r.random(),
				color, op * r.uniform(0.4, 1), (0.4, 0.5))


def mist(a, cx, cy, rx, ry, color="#f6f1e4", op=0.8):
	r = a.rng
	for _ in range(4):
		a.ellipse(cx + r.uniform(-rx, rx) * 0.4, cy + r.uniform(-ry, ry) * 0.6, rx * r.uniform(0.5, 0.9),
				  ry * r.uniform(0.6, 1.0), color, op * 0.55, "b30")


def cloud(a, cx, cy, w, light="#fffaf0", shade="#b9c3da", op=1.0, curl=True):
	"""A woodblock cloud: heaped round puffs, each with a brushed upper edge."""
	r = a.rng
	puffs = []
	n = max(4, int(w / 58))
	for i in range(n):
		t = (i + 0.5) / n
		rad = w * 0.08 + w * 0.13 * math.sin(math.pi * t) * r.uniform(0.75, 1.2)
		puffs.append((cx - w / 2 + w * t, cy - rad * 0.45, rad))
	line = mix(shade, "#2c3a5c", 0.3)
	# The big puffs of the middle go in last, in front.
	for x, y, rad in sorted(puffs, key=lambda p: p[2]):
		fill = a.lin([(0, light, 1), (0.5, mix(light, shade, 0.3), 0.97), (1, shade, 0)], 0, y - rad, 0, y + rad, True)
		a.ellipse(x, y, rad, rad, fill, op, "rough")
		if curl:
			a.brush([(x + math.cos(t) * rad * 0.97, y + math.sin(t) * rad * 0.97)
					 for t in [3.35 + k * 0.17 for k in range(17)]], max(2.0, rad * 0.05), line, op * 0.5, (0.4, 0.4))
			if r.random() < 0.3:
				side = r.choice((-1, 1))
				sx, sy = x + side * rad * 0.2, y - rad * 0.2
				spiral = []
				for k in range(22):
					t = k * 0.36
					rr = rad * 0.34 * (1 - k / 25)
					spiral.append((sx + side * math.cos(t + 3.6) * rr, sy + math.sin(t + 3.6) * rr * 0.8))
				a.brush(spiral, max(2.0, rad * 0.055), line, op * 0.45, (0.3, 0.6))


def pagoda(a, x, y, s, color="#2c2a33", op=1.0):
	for i in range(4):
		w = s * (1.0 - i * 0.17)
		yy = y - i * s * 0.42
		a.path(pts_path([(x - w * 0.34, yy + 2), (x + w * 0.34, yy + 2), (x + w * 0.3, yy - s * 0.3),
						 (x - w * 0.3, yy - s * 0.3)], True), mix(color, RED, 0.65), op, "ink")
		a.brush([(x, yy), (x, yy - s * 0.2)], w * 0.12, color, op, (0.01, 0.01), None, 0.0)
		a.path("M%.1f %.1f Q%.1f %.1f %.1f %.1f L%.1f %.1f Q%.1f %.1f %.1f %.1f Z" % (
			x - w * 0.66, yy - s * 0.3, x - w * 0.3, yy - s * 0.31, x - w * 0.22, yy - s * 0.46,
			x + w * 0.22, yy - s * 0.46, x + w * 0.3, yy - s * 0.31, x + w * 0.66, yy - s * 0.3), color, op, "ink")
		a.brush([(x - w * 0.62, yy - s * 0.30), (x - w * 0.34, yy - s * 0.27), (x, yy - s * 0.42),
				 (x + w * 0.34, yy - s * 0.27), (x + w * 0.62, yy - s * 0.30)], s * 0.09, color, op, (0.15, 0.15))
	a.brush([(x, y - s * 1.65), (x, y - s * 2.05)], s * 0.05, color, op, (0.05, 0.6))


def torii(a, x, y, s, op=1.0):
	red = "#b0352c"
	for side in (-1, 1):
		a.brush([(x + side * s * 0.36, y), (x + side * s * 0.31, y - s * 0.95)], s * 0.1, red, op, (0.02, 0.05))
	a.brush([(x - s * 0.7, y - s * 1.08), (x, y - s * 0.98), (x + s * 0.7, y - s * 1.08)], s * 0.13, red, op,
			(0.12, 0.12))
	a.brush([(x - s * 0.72, y - s * 1.16), (x, y - s * 1.07), (x + s * 0.72, y - s * 1.16)], s * 0.06, INK, op,
			(0.12, 0.12))
	a.brush([(x - s * 0.45, y - s * 0.74), (x + s * 0.45, y - s * 0.74)], s * 0.08, red, op, (0.05, 0.05))


def planet(a, cx, cy, r, base, bands=(), ring=None, craters=0):
	rr = a.rng
	cid = a.uid()
	a.defs.append('<clipPath id="%s"><circle cx="%.1f" cy="%.1f" r="%.1f"/></clipPath>' % (cid, cx, cy, r))

	def ring_half(front):
		sweep = 0 if front else 1
		for k, (rx, wd, col, op) in enumerate(ring or []):
			d = "M%.1f %.1f A%.1f %.1f 0 0 %d %.1f %.1f" % (cx - r * rx, cy, r * rx, r * rx * 0.28, sweep,
															cx + r * rx, cy)
			a.add('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" opacity="%.2f" filter="url(#ink)" '
				  'transform="rotate(-18 %.1f %.1f)"/>' % (d, col, r * wd, op, cx, cy))

	a.glow(cx, cy, r * 1.45, mix(base, "#ffffff", 0.35), 0.3)
	ring_half(False)
	a.ellipse(cx, cy, r, r, base)
	a.add('<g clip-path="url(#%s)">' % cid)
	for dy, wd, col, op in bands:
		a.brush([(cx - r * 1.2, cy + r * dy), (cx - r * 0.3, cy + r * (dy + 0.1)), (cx + r * 0.4, cy + r * (dy + 0.04)),
				 (cx + r * 1.2, cy + r * (dy - 0.05))], r * wd, col, op, (0.05, 0.05), "rough", 0.35)
	for _ in range(craters):
		an, d = rr.random() * math.tau, math.sqrt(rr.random()) * r * 0.85
		cr = rr.uniform(0.05, 0.16) * r
		x, y = cx + math.cos(an) * d, cy + math.sin(an) * d
		a.ellipse(x, y, cr, cr * 0.85, mix(base, INK, 0.35), 0.6, "ink")
		a.brush([(x - cr, y), (x, y + cr), (x + cr, y)], cr * 0.25, mix(base, "#ffffff", 0.5), 0.7)
	a.ellipse(cx, cy, r, r, base, 0.25, "cloudy")
	shade = a.rad([(0, "#000000", 0), (0.55, "#0c0a24", 0.05), (1, "#0c0a24", 0.85)], 0.3, 0.3, 0.85)
	a.ellipse(cx, cy, r * 1.02, r * 1.02, shade)
	a.add("</g>")
	a.brush([(cx + math.cos(t / 10) * r, cy + math.sin(t / 10) * r) for t in range(5, 52)], r * 0.045,
			mix(base, INK, 0.6), 0.8, (0.3, 0.3))
	a.brush([(cx + math.cos(t / 10) * r * 0.95, cy + math.sin(t / 10) * r * 0.95) for t in range(31, 49)], r * 0.05,
			"#fff3dc", 0.55, (0.4, 0.4))
	ring_half(True)


def galaxy(a, cx, cy, r, tilt, rot, core="#ffe9c0", arm="#8fb6e8", outer="#7a5fb8", op=1.0, stars=420):
	rr = a.rng
	a.add('<g transform="translate(%.1f %.1f) rotate(%.1f) scale(1 %.3f)">' % (cx, cy, rot, tilt))
	a.glow(0, 0, r * 1.15, outer, 0.35 * op)
	for turn in (0.0, math.pi):
		def pt(t, off=0.0):
			an = turn + t * 4.2
			d = r * (0.08 + 0.92 * t) + off
			return (math.cos(an) * d, math.sin(an) * d)
		line = [pt(i / 24) for i in range(25)]
		a.brush(line, r * 0.3, outer, 0.45 * op, (0.05, 0.7), "cloudy")
		a.brush(line, r * 0.13, arm, 0.65 * op, (0.05, 0.7), "rough")
		a.brush([pt(i / 24, r * 0.035) for i in range(25)], r * 0.025, "#eef4ff", 0.55 * op, (0.05, 0.8))
		for _ in range(stars // 2):
			t = rr.random()
			x, y = pt(t, rr.gauss(0, r * 0.07))
			a.dot(x, y, rr.uniform(0.6, 1.8), rr.choice(["#ffffff", arm, core]), op * rr.uniform(0.3, 0.95) * (1.1 - t * 0.5))
	a.glow(0, 0, r * 0.34, core, op)
	a.dot(0, 0, r * 0.045, "#fffdf2", op)
	a.add("</g>")


def nebula(a, cx, cy, rx, ry, colors, op=0.5, rot=0):
	r = a.rng
	for col in colors:
		a.ellipse(cx + r.uniform(-0.3, 0.3) * rx, cy + r.uniform(-0.3, 0.3) * ry, rx * r.uniform(0.45, 0.75),
				  ry * r.uniform(0.45, 0.75), a.rad([(0, col, 1), (0.6, col, 0.55), (1, col, 0)]), op, "cloudy",
				  rot + r.uniform(-20, 20))


def red_galaxy(a, cx, cy, r, rot, color, op=1.0):
	"""A galaxy stretched into a streak by the expansion of space."""
	a.add('<g transform="translate(%.1f %.1f) rotate(%.1f)">' % (cx, cy, rot))
	a.glow(0, 0, r, color, 0.55 * op, r * 0.2)
	a.brush([(-r, 4), (-r * 0.4, -3), (0, 0), (r * 0.4, 3), (r, -4)], r * 0.07, color, 0.8 * op, (0.5, 0.5), "rough")
	a.glow(0, 0, r * 0.2, "#ffc9a0", op, r * 0.1)
	for _ in range(60):
		a.dot(a.rng.gauss(0, r * 0.35), a.rng.gauss(0, r * 0.045), a.rng.uniform(0.6, 1.5),
			  mix(color, "#ffffff", a.rng.random() * 0.5), op * 0.8)
	a.add("</g>")


# --- Biomes ------------------------------------------------------------------

def sky(name, stops, extras=None, grain=0.09, tone="0.45 0.38 0.28", washes=0.28):
	a = Art(name + "_sky", W, H)
	a.rect(0, 0, W, H, a.lin([(o, c, 1) for o, c in stops]))
	r = a.rng
	for _ in range(9):
		col = r.choice([s[1] for s in stops])
		a.ellipse(r.uniform(0, W), r.uniform(0, H), r.uniform(180, 420), r.uniform(40, 130), col, washes, "cloudy")
	if extras:
		extras(a)
	a.grain(grain, tone)
	return a


def pond():
	def sun(a):
		a.glow(530, 250, 150, "#e9a582", 0.35)
		a.ellipse(530, 250, 66, 66, "#d4604a", 0.72, "ink")

	out = [sky("pond", [(0, "#efe6d2"), (0.45, "#e6e3cf"), (1, "#c6dad2")], sun)]

	a = Art("pond_vista", W, H)
	mountain(a, ridge_points(a, -60, 500, [(90, 420), (200, 350), (300, 455), (380, 430)], 560), "#8fa3a2", 0.55, 640, 3)
	mountain(a, ridge_points(a, 260, 780, [(420, 500), (540, 395), (640, 470)], 570), "#7f9593", 0.5, 660, 3)
	mist(a, 250, 580, 420, 36)
	# Water.
	water = a.lin([(0, "#b7d0c9", 0), (0.05, "#a9c9c3", 0.95), (0.5, "#97bfbb", 0.95), (1, "#80ada9", 0.95)],
				  0, 640, 0, H, True)
	a.path("M-20 650 Q200 632 400 646 T740 640 V1300 H-20 Z", water, 1.0, "ink")
	for _ in range(12):
		a.ellipse(a.rng.uniform(0, W), a.rng.uniform(720, 1250), a.rng.uniform(90, 260), a.rng.uniform(10, 30),
				  a.rng.choice(["#5f938f", "#d9e8dd"]), 0.3, "wash")
	# Far bank with trees and their reflections.
	bank = [(-20, 668), (60, 628), (170, 640), (300, 662), (420, 668), (540, 640), (650, 622), (740, 640)]
	a.path(pts_path(smooth(bank) + [(740, 682), (500, 690), (200, 684), (-20, 694)], True), "#6d8569", 0.95, "rough")
	a.brush(bank, 7, "#33453a", 0.85, (0.2, 0.2), "ink", 0.5)
	for x, y, rx, ry in ((30, 604, 58, 40), (112, 622, 40, 28), (262, 646, 34, 20), (486, 646, 44, 24), (700, 596, 54, 42)):
		broadleaf(a, x, y, rx, ry, "#5d7a5c", 0.95)
		water_lines(a, 9, x - rx, x, 696, 752, "#4f7168", 0.7, (rx * 0.6, rx * 1.3))
	# The willow on the right bank.
	a.brush([(668, 672), (646, 580), (612, 520), (566, 486)], 22, "#3a3129", 0.95, (0.01, 0.6))
	a.brush([(644, 575), (668, 500), (700, 455)], 12, "#3a3129", 0.95, (0.05, 0.6))
	willow(a, 590, 478, 92, 170, 0.95, "#6b9460", 40)
	willow(a, 682, 455, 60, 190, 0.95, "#5f8a58", 24)
	willow(a, 610, 800, 70, 70, 0.22, "#3f6a58", 16)
	for x, h in ((40, 40), (190, 30), (350, 24), (560, 34)):
		reeds(a, x, 690, 14, h * 1.4, "#56704a", 0.9)
	water_lines(a, 70, -20, 640, 710, 1270, "#f3f7ec", 0.75)
	water_lines(a, 40, -20, 640, 710, 1270, "#3f7672", 0.4)
	for x, y, rx in ((110, 800, 34), (160, 822, 22), (610, 905, 52), (540, 936, 28), (90, 1040, 68), (185, 1088, 38),
					 (640, 1140, 80), (330, 760, 16), (370, 772, 11), (520, 1215, 60)):
		lily(a, x, y, rx, "#6c9c68", 0.85)
	blossom(a, 618, 900, 30, 0.9)
	blossom(a, 82, 1032, 36, 0.9)
	out.append(a)

	a = Art("pond_a", 300, 420)
	a.brush([(-20, 50), (80, 58), (160, 40), (230, 60)], 13, "#3d352b", 0.9, (0.02, 0.7))
	willow(a, 110, 70, 100, 300, 0.85, "#668f5c", 34)
	out.append(a)
	a = Art("pond_b", 300, 260)
	reeds(a, 70, 215, 30, 165, "#56774a")
	rock(a, 55, 218, 105, 32, "#7d8578")
	a.fade(208, 244)
	water_lines(a, 9, 30, 200, 225, 250, "#3f7672", 0.7, (30, 70))
	out.append(a)
	a = Art("pond_c", 300, 140)
	lily(a, 100, 66, 74, "#6c9c68")
	lily(a, 208, 92, 46, "#7ba870")
	lily(a, 180, 40, 28, "#6c9c68")
	blossom(a, 96, 62, 30)
	out.append(a)
	out.append(pinnacle("pond_d", "#8aa09c", "#eeeadb", "temple"))
	return out


def river():
	out = [sky("river", [(0, "#d9e2dc"), (0.4, "#ebe4d0"), (1, "#c3d5cc")])]

	a = Art("river_vista", W, H)
	mountain(a, ridge_points(a, -40, 520, [(70, 330), (190, 190), (280, 310), (380, 280)], 520), "#93a9ad", 0.55, 620, 4, 3)
	mountain(a, ridge_points(a, 260, 760, [(400, 380), (520, 220), (610, 330), (690, 280)], 540), "#859ea2", 0.55, 640, 4, 3)
	mist(a, 360, 500, 460, 42)
	mountain(a, ridge_points(a, -80, 420, [(40, 500), (150, 450), (250, 560)], 640), "#6d8a74", 0.8, 900, 5, 14)
	mountain(a, ridge_points(a, 330, 800, [(470, 560), (590, 470), (690, 520)], 650), "#66836f", 0.8, 900, 5, 14)
	# Meadows, then the river winding down from the hills.
	a.path("M-20 640 Q180 590 340 636 Q520 590 740 610 V1300 H-20 Z",
		   a.lin([(0, "#9fb08a", 0.9), (0.6, "#8a9f7a", 0.85), (1, "#738a69", 0.85)]), 1.0, "wash")
	left = [(338, 630), (322, 676), (392, 740), (372, 820), (200, 920), (176, 1040), (110, 1160), (40, 1320)]
	right = [(352, 630), (356, 672), (454, 736), (478, 830), (372, 942), (428, 1052), (560, 1160), (650, 1320)]
	a.path(pts_path(smooth(left) + smooth(right)[::-1], True),
		   a.lin([(0, "#dbe9e4", 1), (0.35, "#a9cdc9", 1), (1, "#7cacae", 1)]), 1.0, "ink")
	for side in (left, right):
		a.brush(side, 9, "#3f5348", 0.75, (0.05, 0.1), "rough", 0.6)
	for y, x0, x1 in ((760, 390, 430), (860, 300, 400), (960, 215, 350), (1070, 200, 420), (1180, 150, 530), (1250, 100, 560)):
		water_lines(a, 8, x0, x1 - 60, y - 30, y + 30, "#f4f8f0", 0.9, (20, 80))
	for x, y, s in ((300, 700, 14), (470, 770, 18), (168, 960, 34), (452, 990, 28), (90, 1170, 58), (590, 1140, 48),
					(330, 1110, 20), (640, 1260, 66)):
		rock(a, x, y, s, s * 0.6, "#7e8279")
		water_lines(a, 3, x - s, x, y + s * 0.3, y + s * 0.6, "#f4f8f0", 0.9, (s, s * 1.6))
	for x, y, s in ((60, 760, 54), (130, 735, 40), (600, 730, 46), (668, 764, 62), (540, 706, 30), (230, 690, 26)):
		a.brush([(x, y + s), (x + 3, y)], s * 0.14, "#46372a", 0.9, (0.02, 0.5))
		broadleaf(a, x, y - s * 0.2, s, s * 0.75, "#5a7d5a", 0.95)
	for x, y in ((60, 1000), (660, 980), (30, 880)):
		reeds(a, x, y, 16, 60, "#56704a", 0.85)
	out.append(a)

	a = Art("river_a", 320, 340)
	a.brush([(-30, 280), (50, 230), (100, 160), (175, 115)], 30, "#43352a", 1.0, (0.01, 0.7), "ink", 0.35)
	a.brush([(80, 195), (90, 110), (70, 60)], 13, "#43352a", 1.0, (0.01, 0.7))
	broadleaf(a, 180, 105, 105, 56, "#587d55")
	broadleaf(a, 80, 58, 76, 46, "#678c5c")
	broadleaf(a, 236, 146, 56, 32, "#739a62")
	rock(a, 20, 300, 100, 40, "#77796f")
	a.fade(268, 328)
	out.append(a)
	a = Art("river_b", 320, 240)
	rock(a, 40, 140, 150, 76, "#767b73")
	rock(a, 185, 180, 76, 40, "#8a8e82")
	reeds(a, 60, 88, 18, 70)
	water_lines(a, 18, 0, 210, 190, 232, "#f4f8f0", 0.95, (30, 80))
	water_lines(a, 8, 0, 210, 196, 236, "#3f7672", 0.6, (30, 80))
	out.append(a)
	a = Art("river_c", 280, 120)
	mist(a, 140, 60, 110, 24, "#f6f4ea", 0.85)
	a.fade(0, 34, True)
	a.fade(86, 120)
	out.append(a)
	out.append(pinnacle("river_d", "#86a099", "#eef0e4", "pine"))
	return out


def pinnacle(name, color, fog, crown):
	"""A far rock spire standing in its own mist."""
	a = Art(name, 260, 380)
	spire = ridge_points(a, 40, 220, [(72, 210), (92, 120), (126, 92), (150, 130), (166, 118), (190, 230)], 330, 7)
	mountain(a, spire, color, 0.95, 350, 5, 7)
	if crown == "pine":
		pine(a, 124, 100, 64, 0.95, lean=0.16, dark=mix(color, INK, 0.45))
		pine(a, 166, 122, 36, 0.9, lean=0.3, dark=mix(color, INK, 0.45))
	elif crown == "temple":
		pagoda(a, 128, 100, 34, mix(color, INK, 0.6))
	else:
		pine(a, 126, 100, 58, 0.95, True, 0.1)
	a.fade(230, 345)
	mist(a, 130, 300, 100, 22, fog, 0.9)
	return a


def cliff_side(a, inner, color, x_out, y0, y1, op=0.95):
	"""A tall rock face from the screen edge to the ragged `inner` line."""
	poly = [(x_out, y0)] + smooth(inner, 5) + [(x_out, y1)]
	fill = a.lin([(0, mix(color, "#ffffff", 0.18), 0.92), (0.55, color, 0.95), (1, color, 0.35)], 0, y0, 0, y1, True)
	a.path(pts_path(poly, True), fill, op, "rough")
	r = a.rng
	edge = smooth(inner, 8)
	direction = 1 if x_out < inner[0][0] else -1
	for _ in range(75):
		px, py = edge[r.randrange(len(edge))]
		x = px - direction * r.uniform(4, 130)
		ln = r.uniform(30, 150)
		a.brush([(x, py), (x - direction * r.uniform(2, 16), py + ln * 0.5), (x - direction * r.uniform(-4, 26), py + ln)],
				r.uniform(3, 13), mix(color, INK, r.uniform(0.4, 0.75)), r.uniform(0.2, 0.55) * op, (0.1, 0.8), "rough")
	for i in range(0, len(edge) - 8, 14):
		a.brush(edge[i:i + 18:2], r.uniform(5, 11), mix(color, INK, 0.7), 0.8 * op, (0.2, 0.35))


def gorge():
	out = [sky("gorge", [(0, "#d3ddd9"), (0.5, "#c9d9d4"), (1, "#a9c4c1")], tone="0.25 0.33 0.32")]

	a = Art("gorge_vista", W, H)
	mountain(a, ridge_points(a, 40, 680, [(150, 260), (240, 330), (330, 190), (420, 250), (520, 170), (600, 300)], 500),
			 "#8ba3a3", 0.6, 800, 4, 16)
	# The lip of the fall and the falling water.
	mountain(a, ridge_points(a, 120, 600, [(230, 420), (300, 455), (420, 455), (500, 400)], 520), "#5d7775", 0.9, 1000, 6, 20)
	fall = a.lin([(0, "#e6f1ee", 1), (0.6, "#cfe3df", 0.92), (1, "#dcecea", 0)], 0, 455, 0, 1130, True)
	a.path("M318 456 Q360 444 404 456 C420 640 440 900 476 1130 L244 1130 C286 900 306 640 318 456 Z", fill=fall, filt="rough")
	for _ in range(46):
		t = a.rng.random()
		x = 322 + t * 78
		y = a.rng.uniform(462, 800)
		spread = (t - 0.5) * 120
		a.brush([(x, y), (x + spread * 0.2, y + 90), (x + spread * 0.55, y + a.rng.uniform(170, 280))],
				a.rng.uniform(1.5, 4.5), a.rng.choice(["#7fb0b0", "#9cc6c2", "#5b9195"]), 0.6, (0.3, 0.6))
	cliff_side(a, [(150, 250), (214, 330), (190, 430), (262, 520), (230, 640), (268, 760), (196, 900), (214, 1040), (150, 1180)],
			   "#56706c", -60, 230, 1300)
	cliff_side(a, [(600, 170), (522, 280), (552, 380), (470, 470), (500, 610), (448, 730), (540, 860), (516, 1030), (600, 1200)],
			   "#4f6866", 780, 150, 1300)
	mist(a, 360, 1090, 330, 70, "#f4f7f0", 1.0)
	mist(a, 200, 940, 200, 34, "#eef3ec", 0.7)
	for x, y, h, lean in ((168, 300, 92, 0.08), (206, 345, 62, 0.14), (560, 232, 104, -0.1), (512, 300, 60, -0.18),
						  (246, 522, 70, 0.2), (472, 474, 76, -0.22), (116, 252, 70, 0.0), (640, 172, 74, 0.0)):
		pine(a, x, y, h, 0.95, lean=lean)
	for x, y, s in ((150, 1180, 90), (590, 1200, 110), (262, 1140, 44), (470, 1150, 52)):
		rock(a, x, y, s, s * 0.55, "#5f7270")
	water_lines(a, 40, 100, 540, 1150, 1270, "#f4f8f0", 0.9)
	a.veil("#a9c0bd", 0.5, 200)
	out.append(a)

	a = Art("gorge_a", 300, 340)
	rock(a, 20, 260, 150, 66, "#5c726e")
	pine(a, 72, 228, 200, lean=0.2)
	pine(a, 140, 240, 100, lean=0.34)
	a.fade(232, 305)
	mist(a, 90, 282, 130, 20, "#e4ece8", 0.75)
	out.append(a)
	a = Art("gorge_b", 260, 420)
	rock(a, 10, 190, 150, 110, "#5a736f")
	rock(a, 70, 150, 90, 56, "#66807b")
	pine(a, 118, 106, 82, lean=0.3)
	a.fade(200, 300)
	mist(a, 80, 272, 100, 22, "#e4ece8", 0.8)
	out.append(a)
	a = Art("gorge_c", 340, 160)
	mist(a, 170, 80, 130, 34, "#f4f7f0", 0.9)
	a.fade(0, 40, True)
	a.fade(120, 160)
	out.append(a)
	out.append(pinnacle("gorge_d", "#66827e", "#e4ece8", "pine"))
	return out


def peak(a, apex, base_y, half, color, op=1.0, snow="#f7f8fb"):
	"""One crag with a snow cap and dark gullies."""
	r = a.rng
	x, y = apex
	h = base_y - y
	left = [(x - half, base_y), (x - half * 0.62, y + h * 0.66), (x - half * 0.36, y + h * 0.34),
			(x - half * 0.16, y + h * 0.2), apex]
	right = [(x + half * 0.2, y + h * 0.24), (x + half * 0.42, y + h * 0.3), (x + half * 0.66, y + h * 0.68),
			 (x + half, base_y)]
	ridge = ridge_points(a, x - half, x + half, (left[1:] + right[:-1]), base_y, 9)
	mountain(a, ridge, color, op, base_y + 160)
	cap = [(x - half * 0.36, y + h * 0.34), (x - half * 0.16, y + h * 0.19), apex, (x + half * 0.2, y + h * 0.24),
		   (x + half * 0.42, y + h * 0.31), (x + half * 0.3, y + h * 0.5), (x + half * 0.17, y + h * 0.36),
		   (x + half * 0.04, y + h * 0.56), (x - half * 0.06, y + h * 0.36), (x - half * 0.2, y + h * 0.5),
		   (x - half * 0.24, y + h * 0.36)]
	a.path(pts_path(cap, True), snow, op * 0.95, "rough")
	a.brush(left[1:] + right[:-1], 8, mix(color, INK, 0.65), op, (0.25, 0.3), "ink", 0.45)
	for _ in range(22):
		sx = x + r.uniform(-0.6, 0.6) * half
		sy = y + h * r.uniform(0.35, 0.8)
		side = -1 if sx < x else 1
		ln = r.uniform(30, 100)
		a.brush([(sx, sy), (sx + side * ln * 0.25, sy + ln * 0.55), (sx + side * ln * 0.3, sy + ln)], r.uniform(3, 9),
				mix(color, INK, 0.55), op * r.uniform(0.25, 0.55), (0.1, 0.8), "rough")


def summit():
	def moon(a):
		a.glow(150, 230, 130, "#ffffff", 0.6)
		a.ellipse(150, 230, 46, 46, "#fbf7ee", 0.9, "ink")

	out = [sky("summit", [(0, "#b9bdd6"), (0.45, "#dbd5dd"), (0.75, "#eadfd6"), (1, "#c9cfda")], moon,
			   tone="0.30 0.30 0.42")]

	a = Art("summit_vista", W, H)
	peak(a, (110, 520), 830, 220, "#9aa3bd", 0.7)
	peak(a, (620, 470), 830, 250, "#959eb8", 0.7)
	mist(a, 360, 760, 480, 50, "#f2eef0", 0.9)
	peak(a, (390, 390), 960, 330, "#6e7694", 0.95)
	mist(a, 200, 880, 300, 46, "#f2eef0", 0.95)
	peak(a, (80, 740), 1080, 230, "#5d6480", 1.0)
	torii(a, 108, 775, 60)
	peak(a, (560, 700), 1100, 250, "#565d7a", 1.0)
	rock(a, 562, 736, 56, 20, "#565d7a", snow=True)
	pagoda(a, 562, 728, 72)
	mist(a, 330, 1070, 420, 60, "#f4f1f2", 1.0)
	for x, y, h in ((160, 850, 54), (188, 880, 38), (548, 790, 48), (690, 800, 62), (44, 830, 46)):
		pine(a, x, y, h, 0.95, True)
	cloud(a, 150, 1190, 380, "#fbf8f4", "#b4bdd4", 0.95)
	cloud(a, 560, 1220, 420, "#fbf8f4", "#b4bdd4", 0.95)
	a.veil("#c3c6da", 0.45, 330)
	out.append(a)

	a = Art("summit_a", 300, 320)
	rock(a, 20, 230, 170, 80, "#666d88", snow=True)
	rock(a, 90, 176, 74, 46, "#727a96", snow=True)
	pine(a, 116, 150, 120, snow=True, lean=0.14)
	a.fade(208, 278)
	mist(a, 100, 260, 140, 20, "#eceaf2", 0.85)
	out.append(a)
	a = Art("summit_b", 300, 360)
	cliff_side(a, [(40, 40), (130, 80), (112, 150), (180, 196), (130, 260), (90, 330)], "#6b728e", -40, 30, 350)
	for pts in ([(-10, 42), (60, 46), (128, 80)], [(108, 152), (150, 170), (180, 196)], [(100, 270), (116, 262), (130, 258)]):
		a.brush(pts, 20, "#f7f8fb", 1.0, (0.2, 0.3), "rough")
	pine(a, 150, 182, 72, snow=True, lean=0.24)
	a.fade(200, 318)
	mist(a, 96, 288, 110, 22, "#eceaf2", 0.85)
	out.append(a)
	a = Art("summit_c", 340, 150)
	cloud(a, 170, 96, 250, "#fbf8f4", "#b4bdd4", 0.95)
	out.append(a)
	out.append(pinnacle("summit_d", "#7d84a2", "#eceaf2", "snow"))
	return out


def open_sky():
	def sun(a):
		a.glow(560, 760, 330, "#ffdf9e", 0.8)
		a.ellipse(560, 760, 62, 62, "#fff1c4", 0.95, "ink")
		for y in (690, 772, 815):
			a.brush([(330, y), (480, y - 8), (720, y + 4)], 8, "#f7c39b", 0.6, (0.4, 0.4), "rough")

	out = [sky("sky", [(0, "#8fb4d8"), (0.35, "#b9d0e0"), (0.62, "#f3d9bd"), (1, "#d9c3cf")], sun,
			   tone="0.35 0.35 0.5")]

	a = Art("sky_vista", W, H)
	peak(a, (130, 850), 1040, 130, "#8d8fb4", 0.65, "#fff4ee")
	peak(a, (214, 905), 1050, 100, "#9a9cc0", 0.55, "#fff4ee")
	for x, y, w, l, s in ((90, 990, 300, "#fdeee0", "#b7a9cc"), (360, 975, 260, "#fdeee0", "#b7a9cc"),
						  (640, 985, 320, "#fceada", "#b7a9cc"), (230, 1075, 380, "#fff6ea", "#a9a9cd"),
						  (540, 1090, 400, "#fff3e4", "#a9a9cd"), (60, 1170, 380, "#fff9f0", "#9fabce"),
						  (390, 1200, 420, "#fff9f0", "#9fabce"), (690, 1180, 360, "#fff9f0", "#9fabce"),
						  (200, 1300, 520, "#fdfaf4", "#93a4ca"), (560, 1310, 520, "#fdfaf4", "#93a4ca")):
		cloud(a, x, y, w, l, s, 0.98)
	# Far birds.
	for x, y, s in ((200, 640, 16), (240, 668, 11), (172, 676, 9)):
		a.brush([(x - s, y - s * 0.3), (x - s * 0.4, y - s * 0.4), (x, y)], 3, "#3c3a52", 0.75, (0.6, 0.1))
		a.brush([(x, y), (x + s * 0.4, y - s * 0.4), (x + s, y - s * 0.3)], 3, "#3c3a52", 0.75, (0.1, 0.6))
	out.append(a)

	a = Art("sky_a", 420, 220)
	cloud(a, 210, 150, 300, "#fff8ee", "#aab4d6")
	out.append(a)
	a = Art("sky_b", 320, 170)
	cloud(a, 160, 112, 220, "#fdefe4", "#c3aac8")
	out.append(a)
	a = Art("sky_c", 420, 90)
	for y, x0, x1 in ((34, 20, 300), (52, 90, 400), (68, 60, 230)):
		a.brush([(x0, y), ((x0 + x1) / 2, y - 8), (x1, y)], 11, "#fffaf2", 0.75, (0.4, 0.5), "rough")
	out.append(a)
	return out


def orbit():
	out = [sky("orbit", [(0, "#0b0d24"), (0.45, "#141b40"), (0.75, "#27406e"), (1, "#3b668f")],
			   lambda a: a.stars(150, y1=760, big=0.03), grain=0.07, tone="0.55 0.6 0.9", washes=0.1)]

	a = Art("orbit_vista", W, H)
	cx, cy, r = 360, 2180, 1240
	a.add('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="#6fd0e8" stroke-width="70" opacity="0.55" filter="url(#b30)"/>' % (cx, cy, r + 26))
	a.add('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="#f2b07a" stroke-width="18" opacity="0.5" filter="url(#b14)"/>' % (cx, cy, r + 8))
	cid = a.uid()
	a.defs.append('<clipPath id="%s"><circle cx="%d" cy="%d" r="%d"/></clipPath>' % (cid, cx, cy, r))
	a.ellipse(cx, cy, r, r, a.lin([(0, "#4a93b0", 1), (0.08, "#2a6a92", 1), (0.2, "#163a66", 1), (1, "#0d2244", 1)],
								  0, cy - r, 0, cy + r, True))
	a.add('<g clip-path="url(#%s)">' % cid)
	for x, y, rx, ry, col in ((150, 1090, 190, 56, "#5d8a70"), (250, 1140, 120, 66, "#4f7a66"),
							  (520, 1040, 150, 40, "#7a8f6c"), (640, 1110, 100, 70, "#5d8a70"),
							  (420, 1250, 160, 60, "#4f7a66")):
		a.ellipse(x, y, rx, ry, col, 0.9, "cloudy")
		a.ellipse(x, y, rx * 0.5, ry * 0.45, "#a59a6c", 0.45, "wash")
	for _ in range(46):
		x, y = a.rng.uniform(0, W), a.rng.uniform(960, 1270)
		ln = a.rng.uniform(40, 190)
		a.brush([(x, y), (x + ln * 0.45, y - a.rng.uniform(4, 22)), (x + ln, y + a.rng.uniform(-8, 10))],
				a.rng.uniform(4, 16), "#eef4f6", a.rng.uniform(0.2, 0.65), (0.4, 0.5), "bleed")
	a.add('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="#9fe4f0" stroke-width="40" opacity="0.6" filter="url(#b14)"/>' % (cx, cy, r))
	a.add("</g>")
	a.brush([(cx + r * math.cos(t), cy + r * math.sin(t)) for t in [-1.99 + i * 0.021 for i in range(41)]], 5,
			"#d9f8ff", 0.85, (0.15, 0.15), "ink")
	a.glow(150, 190, 56, "#f7ecd0", 0.3)
	planet(a, 150, 190, 27, "#c9c3b2", craters=7)
	out.append(a)

	a = Art("orbit_a", 340, 300)
	for k, col in enumerate(("#58d6b4", "#63b8e8", "#9a8ae8")):
		y = 90 + k * 42
		for x in range(50, 300, 11):
			top = y + 30 * math.sin(x / 52 + k) + a.rng.uniform(-6, 6)
			op = 0.2 * math.sin(math.pi * (x - 40) / 270)
			a.brush([(x, top + 62), (x + 5, top + 20), (x + 10, top - a.rng.uniform(10, 34))], 17, col, op,
					(0.3, 0.8), "bleed")
	out.append(a)
	a = Art("orbit_b", 420, 120)
	for y, x0, x1, op in ((48, 30, 330, 0.35), (64, 110, 400, 0.25), (80, 60, 260, 0.2)):
		a.brush([(x0, y), ((x0 + x1) / 2, y - 14), (x1, y)], 14, "#bfe6f2", op, (0.4, 0.5), "bleed")
	out.append(a)
	a = Art("orbit_c", 220, 220)
	for _ in range(36):
		a.dot(a.rng.gauss(110, 34), a.rng.gauss(110, 28), a.rng.uniform(0.6, 1.8), "#eaf2ff", a.rng.uniform(0.3, 0.9))
	a.glow(110, 110, 70, "#8fb6e8", 0.18)
	out.append(a)
	return out


def solar():
	def far(a):
		a.stars(230, big=0.035)

	out = [sky("solar", [(0, "#0d0a22"), (0.5, "#1c1440"), (1, "#2c1d48")], far, grain=0.07, tone="0.6 0.55 0.9", washes=0.12)]

	a = Art("solar_vista", W, H)
	# The sun rising from the lower left corner, with orbit lines around it.
	a.glow(-40, 1270, 620, "#e8782e", 0.55)
	a.glow(-10, 1260, 330, "#ffc04a", 0.85)
	planet_r = 150
	for k in range(34):
		an = -1.75 + k * 0.055
		ln = a.rng.uniform(40, 120)
		a.brush([(-30 + math.cos(an) * 140, 1270 + math.sin(an) * 140),
				 (-30 + math.cos(an + 0.05) * (150 + ln * 0.6), 1270 + math.sin(an + 0.05) * (150 + ln * 0.6)),
				 (-30 + math.cos(an - 0.02) * (150 + ln), 1270 + math.sin(an - 0.02) * (150 + ln))], 16, "#ff9b3d", 0.6,
				(0.05, 0.9), "rough")
	a.ellipse(-30, 1270, planet_r, planet_r, a.rad([(0, "#fff6d0", 1), (0.6, "#ffd062", 1), (1, "#ee8a2e", 1)]), 1.0, "ink")
	for rr, op in ((330, 0.45), (540, 0.34), (780, 0.26), (1060, 0.2)):
		a.brush([(-30 + math.cos(t) * rr, 1270 + math.sin(t) * rr) for t in [-1.62 + i * 0.05 for i in range(34)]], 3,
				"#cbb8ea", op, (0.2, 0.2))
	planet(a, 232, 1040, 19, "#c87a54", craters=4)
	planet(a, 478, 1000, 30, "#4f8fc0", bands=((-0.3, 0.3, "#e8f2f0", 0.7), (0.4, 0.25, "#6aa06e", 0.8)))
	planet(a, 626, 640, 46, "#d9b88a", bands=((-0.4, 0.24, "#a8764e", 0.9), (0.0, 0.2, "#f1e0bc", 0.8),
											   (0.35, 0.28, "#b98a5c", 0.9)))
	planet(a, 140, 420, 16, "#a9a4b8", craters=4)
	out.append(a)

	a = Art("solar_a", 380, 260)
	planet(a, 190, 130, 78, "#d9a85e",
		   bands=((-0.55, 0.22, "#a86c3e", 0.85), (-0.15, 0.2, "#f3dca6", 0.85), (0.25, 0.3, "#b57a48", 0.85),
				  (0.65, 0.2, "#f0d69c", 0.7)),
		   ring=((1.55, 0.2, "#e8d5a8", 0.85), (1.85, 0.09, "#c79a78", 0.8), (2.03, 0.03, "#f3e4c0", 0.7)))
	out.append(a)
	a = Art("solar_b", 240, 240)
	planet(a, 120, 120, 76, "#c2613f", bands=((-0.2, 0.34, "#e29a6a", 0.6), (0.45, 0.2, "#8a3a30", 0.6)), craters=10)
	out.append(a)
	a = Art("solar_c", 160, 160)
	for x, y, size in ((46, 60, 13), (84, 88, 8), (112, 58, 5), (70, 120, 6), (120, 108, 9), (36, 100, 4)):
		rock(a, x, y, size, size * 0.8, "#8a7c88")
	out.append(a)
	return out


def milky():
	def far(a):
		for i in range(7):
			t = i / 6
			nebula(a, 60 + t * 600, 1180 - t * 1040, 260, 130, ["#3b3f86", "#5a3f7e"], 0.5, -55)
		for _ in range(700):
			t = a.rng.random()
			a.dot(60 + t * 600 + a.rng.gauss(0, 80), 1180 - t * 1040 + a.rng.gauss(0, 60), a.rng.uniform(0.4, 1.1),
				  "#e8e4ff", a.rng.uniform(0.2, 0.7))
		a.stars(200, big=0.03)

	out = [sky("galaxy", [(0, "#070716"), (0.55, "#10102c"), (1, "#141030")], far, grain=0.06, tone="0.55 0.6 0.95", washes=0.1)]

	a = Art("galaxy_vista", W, H)
	nebula(a, 140, 380, 240, 180, ["#7a2f6e", "#2f6a8a", "#b0506a"], 0.45, 25)
	nebula(a, 600, 1020, 260, 200, ["#2f7a84", "#4a3a8e", "#2f5a9a"], 0.55, -30)
	galaxy(a, 430, 660, 300, 0.46, -24, op=0.92, stars=800)
	galaxy(a, 120, 1110, 74, 0.34, 34, "#ffd9b0", "#d898b8", "#6a4a90", 0.9, 120)
	a.stars(60, big=0.2)
	out.append(a)

	a = Art("galaxy_a", 420, 320)
	nebula(a, 210, 160, 190, 130, ["#8a3a86", "#c2607a", "#4a3a8e"], 0.6, -20)
	for _ in range(60):
		a.dot(a.rng.gauss(210, 60), a.rng.gauss(160, 40), a.rng.uniform(0.6, 1.6), "#ffe6f0", a.rng.uniform(0.3, 0.9))
	out.append(a)
	a = Art("galaxy_b", 420, 300)
	nebula(a, 210, 150, 190, 120, ["#2f8f8a", "#3a5fa8", "#245a7a"], 0.55, 30)
	for _ in range(50):
		a.dot(a.rng.gauss(210, 60), a.rng.gauss(150, 40), a.rng.uniform(0.6, 1.6), "#e4fbff", a.rng.uniform(0.3, 0.9))
	out.append(a)
	a = Art("galaxy_c", 240, 160)
	galaxy(a, 120, 80, 88, 0.38, -16, "#fff0d0", "#a8c8f0", "#5a6ab0", 1.0, 160)
	out.append(a)
	return out


def deep():
	def far(a):
		nebula(a, 560, 250, 360, 250, ["#4a1030", "#571426"], 0.6, 20)
		nebula(a, 120, 1050, 380, 280, ["#3a0d2e", "#5c1a22"], 0.6, -35)
		for _ in range(200):
			a.dot(a.rng.random() * W, a.rng.random() * H, a.rng.uniform(0.5, 1.3),
				  a.rng.choice(["#ffb098", "#ff7a62", "#ffd9c4"]), a.rng.uniform(0.2, 0.7))

	out = [sky("deep", [(0, "#12040f"), (0.5, "#220817"), (1, "#300b14")], far, grain=0.07, tone="0.9 0.4 0.35", washes=0.1)]

	a = Art("deep_vista", W, H)
	# The cosmic web: faint filaments joining bright knots.
	nodes = []
	for gy in range(8):
		for gx in range(5):
			nodes.append((gx * 190 - 30 + a.rng.uniform(-70, 70), gy * 185 - 10 + a.rng.uniform(-70, 70)))
	done = set()
	for i, p in enumerate(nodes):
		near = sorted(range(len(nodes)), key=lambda j: math.dist(p, nodes[j]))[1:4]
		for j in near:
			key = (min(i, j), max(i, j))
			if key in done:
				continue
			done.add(key)
			q = nodes[j]
			mx = (p[0] + q[0]) / 2 + a.rng.uniform(-36, 36)
			my = (p[1] + q[1]) / 2 + a.rng.uniform(-36, 36)
			a.brush([p, (mx, my), q], 14, "#8e2a3a", 0.24, (0.3, 0.3), "bleed", 0.3)
			a.brush([p, (mx, my), q], 1.6, "#c8584c", 0.22, (0.3, 0.3), "ink", 0.3)
			for _ in range(14):
				t = a.rng.random()
				a.dot(p[0] + (q[0] - p[0]) * t + a.rng.gauss(0, 9), p[1] + (q[1] - p[1]) * t + a.rng.gauss(0, 9),
					  a.rng.uniform(0.5, 1.3), "#ffab8a", 0.4)
	for x, y in nodes:
		a.glow(x, y, a.rng.uniform(10, 22), "#d4503c", 0.4)
		a.dot(x, y, 1.6, "#ffd8b8", 0.6)
	red_galaxy(a, 170, 330, 160, -62, "#e85842", 1.0)
	red_galaxy(a, 556, 930, 210, 48, "#c8384a", 1.0)
	red_galaxy(a, 590, 250, 80, 72, "#ff7a50", 0.8)
	red_galaxy(a, 150, 830, 66, 12, "#ff9a70", 0.7)
	a.fade(0, 260, True)
	out.append(a)

	a = Art("deep_a", 360, 220)
	red_galaxy(a, 180, 110, 165, -22, "#e8503c")
	out.append(a)
	a = Art("deep_b", 240, 240)
	red_galaxy(a, 120, 120, 110, 58, "#c23048")
	out.append(a)
	a = Art("deep_c", 240, 100)
	red_galaxy(a, 120, 50, 104, 8, "#ff8658", 0.9)
	out.append(a)
	return out


# --- Accents and walls -------------------------------------------------------

def accents():
	out = []
	a = Art("fx_ripple", 128, 48)
	for rx, ry, op in ((56, 17, 0.8), (34, 10, 0.55)):
		for start in (0.2, 3.4):
			a.brush([(64 + math.cos(t) * rx, 24 + math.sin(t) * ry) for t in [start + i * 0.16 for i in range(17)]],
					3.4, "#ffffff", op, (0.4, 0.4))
	out.append(a)
	a = Art("fx_streak", 16, 160)
	a.brush([(8, 4), (9, 70), (7, 156)], 7, "#ffffff", 0.95, (0.5, 0.5), None, 0.3)
	out.append(a)
	a = Art("fx_snow", 24, 24)
	a.glow(12, 12, 11, "#ffffff", 0.8)
	a.dot(12, 12, 4, "#ffffff")
	out.append(a)
	a = Art("fx_star", 48, 48)
	a.glow(24, 24, 20, "#ffffff", 0.45)
	for dx, dy in ((22, 0), (0, 22)):
		a.brush([(24 - dx, 24 - dy), (24, 24), (24 + dx, 24 + dy)], 4, "#ffffff", 0.9, (0.5, 0.5), None, 0.0)
	a.dot(24, 24, 3.5, "#ffffff")
	out.append(a)
	return out


WALL_W = 300


def wrapped(a, fn):
	"""Paints `fn(rng_seed)` three times, one screen apart, so the wall repeats."""
	state = a.rng.getstate()
	for dy in (-H, 0, H):
		a.rng.setstate(state)
		a.add('<g transform="translate(0 %d)">' % dy)
		fn()
		a.add("</g>")


def wall_base(a, color, edge_color, inner=286, wobble=5, alpha=1.0):
	"""Solid wall with a gently uneven inner edge; x = 0 is the outer side."""
	p1, p2 = a.rng.random() * 6, a.rng.random() * 6

	def edge(y):
		return inner + wobble * math.sin(math.tau * 5 * y / H + p1) + wobble * 0.6 * math.sin(math.tau * 13 * y / H + p2)

	line = [(edge(y), y) for y in range(-H, 2 * H + 1, 40)]
	fill = a.lin([(0, color, alpha), (0.72, color, alpha), (1, edge_color, alpha)], 0, 0, inner, 0, True)
	a.path(pts_path([(-10, -H)] + line + [(-10, 2 * H)], True), fill)
	return edge


def speckle(a, color_light, color_dark, count, size, op):
	r = a.rng
	items = [(r.uniform(0, 250), r.uniform(0, H), r.uniform(*size), r.random()) for _ in range(count)]
	for dy in (-H, 0, H):
		for x, y, s, k in items:
			a.ellipse(x, y + dy, s * 0.6, s * 3.0, color_light if k < 0.4 else color_dark, op * 0.8, "bleed", (k - 0.5) * 30)


def wall_rock(name, base, light, snow=False, moss=None):
	a = Art(name, WALL_W, H)
	edge = wall_base(a, mix(base, INK, 0.45), base)
	speckle(a, light, mix(base, INK, 0.6), 70, (14, 46), 0.4)

	def strokes():
		r = a.rng
		for i in range(48):
			x = r.uniform(20, 250)
			y = r.uniform(0, H)
			ln = r.uniform(60, 230)
			a.brush([(x, y), (x + r.uniform(-16, 10), y + ln * 0.5), (x + r.uniform(-30, 16), y + ln)],
					r.uniform(4, 16), mix(base, INK, r.uniform(0.5, 0.85)), r.uniform(0.35, 0.8), (0.1, 0.75), "rough")
		for i in range(15):
			y = r.uniform(0, H)
			x = r.uniform(130, 265)
			ledge = [(x - r.uniform(70, 130), y - r.uniform(10, 46)), (x - 30, y - 6), (x + 14, y + r.uniform(4, 30))]
			a.brush(ledge, r.uniform(9, 17), mix(base, INK, 0.75), 0.9, (0.25, 0.35))
			a.brush([(p[0], p[1] - 9) for p in ledge], r.uniform(4, 8), light, 0.65, (0.3, 0.4), "rough")
			if snow:
				a.brush([(p[0], p[1] - 13) for p in ledge], r.uniform(14, 26), "#eef1f8", 0.95, (0.25, 0.3), "rough")
			if moss and r.random() < 0.8:
				reeds(a, x - 20, y - 6, 8, r.uniform(30, 55), moss, 0.9, False)
		a.brush([(edge(y) - 4, y) for y in range(-80, H + 81, 60)], 9, mix(base, INK, 0.8), 0.95, (0.02, 0.02))

	wrapped(a, strokes)
	return a


def wall_bank():
	a = Art("wall_bank", WALL_W, H)
	edge = wall_base(a, "#35493c", "#4d6650")
	speckle(a, "#6d8a5c", "#24352c", 90, (12, 40), 0.55)

	def plants():
		r = a.rng
		for i in range(30):
			y = r.uniform(0, H)
			x = r.uniform(30, 232)
			broadleaf(a, x, y, r.uniform(38, 66), r.uniform(26, 46), r.choice(["#46654a", "#5c7f55", "#395640"]), 0.95)
		for i in range(9):
			y = r.uniform(0, H)
			rock(a, r.uniform(200, 236), y, r.uniform(34, 56), r.uniform(22, 36), "#6e776a")
			reeds(a, r.uniform(200, 240), y - 14, 9, r.uniform(44, 80), "#7a9a55", 0.95)
		a.brush([(edge(y) - 4, y) for y in range(-80, H + 81, 60)], 8, "#1f2e24", 0.9, (0.02, 0.02))

	wrapped(a, plants)
	return a


def wall_cloud():
	a = Art("wall_cloud", WALL_W, H)
	wall_base(a, "#c3cde2", "#d9deec", 250, 8, 1.0)

	def puffs():
		r = a.rng
		for i in range(11):
			y = i * H / 11 + r.uniform(-30, 30)
			cloud(a, r.uniform(40, 130), y, r.uniform(210, 290), "#fff9f2", "#a9b4d4", 0.96)
		for i in range(12):
			y = i * H / 12 + r.uniform(-20, 20)
			cloud(a, r.uniform(178, 212), y + 40, r.uniform(120, 160), "#fffaf4", "#b6b4d6", 0.97)

	wrapped(a, puffs)
	return a


def wall_space():
	a = Art("wall_space", WALL_W, H)
	fill = a.lin([(0, "#05040e", 0.98), (0.8, "#0b0a1c", 0.94), (1, "#15142e", 0.0)], 0, 0, 300, 0, True)
	a.rect(0, -10, 300, H + 20, fill)

	def specks():
		r = a.rng
		for i in range(9):
			a.ellipse(r.uniform(0, 180), r.uniform(0, H), r.uniform(50, 110), r.uniform(70, 190),
					  r.choice(["#2a2a62", "#40245a", "#1c3a5e"]), 0.3, "b30")
		for i in range(120):
			a.dot(r.uniform(0, 262), r.uniform(0, H), r.uniform(0.5, 1.4), "#e8e4ff", r.uniform(0.2, 0.75))
		for y in range(0, H, 80):
			pass
		for x0 in (262, 280):
			pts = [(x0 + 6 * math.sin(math.tau * k * 40 / H * 4), k * 40) for k in range(-2, H // 40 + 3)]
			a.brush(pts, 3.0, "#6f6aa8", 0.35, (0.01, 0.01), "rough")

	wrapped(a, specks)
	return a


def shrink(source, target):
	"""Halves the 2x renders and saves them as WebP."""
	from PIL import Image
	os.makedirs(target, exist_ok=True)
	for name in sorted(os.listdir(source)):
		if name.endswith(".png"):
			image = Image.open(os.path.join(source, name)).convert("RGBA")
			small = image.resize((image.width // 2, image.height // 2), Image.LANCZOS)
			small.save(os.path.join(target, name[:-4] + ".webp"), quality=90, method=6)


def main():
	if len(sys.argv) == 4 and sys.argv[1] == "--shrink":
		shrink(sys.argv[2], sys.argv[3])
		return
	if len(sys.argv) < 2:
		sys.exit("usage: make_art.py <svg dir> [name prefix]")
	target = sys.argv[1]
	only = sys.argv[2] if len(sys.argv) > 2 else ""
	os.makedirs(target, exist_ok=True)
	groups = {
		"pond": pond, "river": river, "gorge": gorge, "summit": summit, "sky": open_sky, "orbit": orbit,
		"solar": solar, "galaxy": milky, "deep": deep, "fx": accents,
		"wall": lambda: [wall_bank(), wall_rock("wall_cliff", "#56706c", "#9db3a8", moss="#6d8a4c"),
						 wall_rock("wall_snow", "#6b728e", "#aab2cc", snow=True), wall_cloud(), wall_space()],
	}
	for key, fn in groups.items():
		if only and not key.startswith(only):
			continue
		for art in fn():
			with open(os.path.join(target, art.name + ".svg"), "w") as f:
				f.write(art.svg())


if __name__ == "__main__":
	main()
