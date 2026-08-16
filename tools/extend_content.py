#!/usr/bin/env python3
"""Add the second content pass and generate matching transparent PNG assets."""

from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENEMIES_DIR = ROOT / "assets" / "enemies"
TOWERS_DIR = ROOT / "assets" / "towers"


ENEMIES = [
    {"id": "volt_mite", "name": "电弧蚁", "short_tip": "快而脆，贴脸成群", "description": "携带失控电荷的快行单位，单只不强，但会用数量逼塔转火。"},
    {"id": "razorback", "name": "刃甲兽", "short_tip": "中速厚甲", "description": "背部装甲像锯齿一样层层叠起，适合用大炮或破甲塔处理。"},
    {"id": "crystal_guard", "name": "晶盾卫", "short_tip": "厚盾慢行", "description": "晶体护盾能吸收大量伤害，先用激光削盾，再用重炮收尾。"},
    {"id": "broodling", "name": "孵化体", "short_tip": "死后裂成三只", "description": "被击毁时会裂出三只电弧蚁，不能只看本体血量。"},
    {"id": "phase_wisp", "name": "相位幽灵", "short_tip": "高速飞行", "description": "在航道外侧短暂相位跃迁，只有对空塔能稳定锁定。"},
    {"id": "sunskipper", "name": "日帆艇", "short_tip": "带护盾的飞行怪", "description": "展开太阳帆吸收第一轮火力，护盾消失后速度会暴露弱点。"},
    {"id": "null_drone", "name": "湮灭无人机", "short_tip": "飞行重装，漏伤高", "description": "自带短程湮灭炮，漏进基地会造成 2 点船体伤害。"},
    {"id": "siege_crawler", "name": "攻城爬兽", "short_tip": "极慢极厚", "description": "移动缓慢但装甲惊人，拖着整条路线的火力时间。"},
    {"id": "repair_beetle", "name": "修复甲虫", "short_tip": "带备用护盾", "description": "背着维修电池的中型单位，护盾使它比同血量怪更难快速击杀。"},
    {"id": "mirror_hydra", "name": "镜像多头兽", "short_tip": "死后裂出分身", "description": "核心破裂后会复制出两只电弧蚁，适合用范围伤害提前压低分身。"},
    {"id": "boss_warden", "name": "轨道监守者", "short_tip": "召唤护卫，残血加速", "description": "第一座轨道闸门的守门首领，会召唤刃甲兽并在残血时冲刺。"},
    {"id": "boss_siren", "name": "虚空歌姬", "short_tip": "飞行召唤，反复补盾", "description": "用共振脉冲召唤相位幽灵，进入低血阶段后会不断补起护盾。"},
    {"id": "boss_colossus", "name": "恒星巨像", "short_tip": "超重装，护盾爆发", "description": "由恒星采掘舰改造而成，召唤攻城爬兽并靠厚甲拖垮防线。"},
    {"id": "boss_swarmcore", "name": "群巢核心", "short_tip": "分裂召唤，末段狂奔", "description": "会把自身的巢核碎片投射成孵化体，末段同时提高移速与召唤频率。"},
    {"id": "boss_singularity", "name": "奇点王座", "short_tip": "终焉首领，多阶段", "description": "压缩航道的奇点实体，补盾、召唤无人机并在最后阶段急速逼近基地。"},
]


TOWERS = [
    {"id": "arc", "name": "弧光线圈", "short_tip": "连锁电弧，兼顾空地", "description": "后期解锁的连锁电弧塔，单发略高于机枪，适合处理中型混编。"},
    {"id": "bastion", "name": "堡垒炮", "short_tip": "重击厚甲，射程更远", "description": "后期解锁的重型单体炮，略高于大炮的单发伤害，专打装甲与 Boss。"},
    {"id": "tempest", "name": "风暴塔", "short_tip": "范围雷暴，能打飞行", "description": "后期解锁的范围雷暴塔，覆盖成群飞行怪与地面潮。"},
    {"id": "frostline", "name": "冻结棱枪", "short_tip": "穿透减速，控场更稳", "description": "后期解锁的控场塔，持续射击会把关键单位拖在火力交叉点。"},
    {"id": "chrono", "name": "时序中继", "short_tip": "扩大邻塔射程与攻速", "description": "后期解锁的支援塔，提升相邻炮塔的射程和攻速，自己不直接开火。"},
]


ENEMY_BALANCE = [
    {"id": "volt_mite", "name": "电弧蚁", "hp": 28, "attack": 2, "defense": 0, "move_speed": 2.8, "gold_drop": 14, "leak_damage": 1},
    {"id": "razorback", "name": "刃甲兽", "hp": 150, "attack": 5, "defense": 6, "move_speed": 0.86, "gold_drop": 36, "leak_damage": 1},
    {"id": "crystal_guard", "name": "晶盾卫", "hp": 112, "attack": 4, "defense": 2, "move_speed": 1.0, "gold_drop": 32, "leak_damage": 1, "shield_hp": 72},
    {"id": "broodling", "name": "孵化体", "hp": 64, "attack": 3, "defense": 1, "move_speed": 1.48, "gold_drop": 22, "leak_damage": 1, "split_count": 3, "split_id": "volt_mite", "split_hp_ratio": 0.24},
    {"id": "phase_wisp", "name": "相位幽灵", "hp": 46, "attack": 3, "defense": 0, "move_speed": 2.35, "gold_drop": 22, "leak_damage": 1, "is_flying": True},
    {"id": "sunskipper", "name": "日帆艇", "hp": 70, "attack": 4, "defense": 1, "move_speed": 1.82, "gold_drop": 28, "leak_damage": 1, "shield_hp": 34, "is_flying": True},
    {"id": "null_drone", "name": "湮灭无人机", "hp": 108, "attack": 5, "defense": 3, "move_speed": 1.26, "gold_drop": 36, "leak_damage": 2, "is_flying": True},
    {"id": "siege_crawler", "name": "攻城爬兽", "hp": 270, "attack": 7, "defense": 10, "move_speed": 0.56, "gold_drop": 52, "leak_damage": 2},
    {"id": "repair_beetle", "name": "修复甲虫", "hp": 98, "attack": 4, "defense": 2, "move_speed": 1.06, "gold_drop": 30, "leak_damage": 1, "shield_hp": 38},
    {"id": "mirror_hydra", "name": "镜像多头兽", "hp": 138, "attack": 5, "defense": 4, "move_speed": 1.12, "gold_drop": 40, "leak_damage": 1, "split_count": 2, "split_id": "volt_mite", "split_hp_ratio": 0.35},
    {"id": "boss_warden", "name": "轨道监守者", "hp": 800, "attack": 14, "defense": 8, "move_speed": 0.66, "gold_drop": 145, "leak_damage": 3, "is_boss": True, "phases": [{"hp_threshold": 0.7, "summon_id": "razorback", "summon_count": 2}, {"hp_threshold": 0.4, "shield_hp": 220, "speed_modifier": -0.12}, {"hp_threshold": 0.18, "speed_modifier": 0.45, "summon_id": "volt_mite", "summon_count": 6}]},
    {"id": "boss_siren", "name": "虚空歌姬", "hp": 800, "attack": 13, "defense": 7, "move_speed": 0.82, "gold_drop": 165, "leak_damage": 3, "is_boss": True, "phases": [{"hp_threshold": 0.74, "summon_id": "phase_wisp", "summon_count": 4}, {"hp_threshold": 0.48, "shield_hp": 300, "speed_modifier": -0.18}, {"hp_threshold": 0.2, "speed_modifier": 0.32, "summon_id": "sunskipper", "summon_count": 4}]},
    {"id": "boss_colossus", "name": "恒星巨像", "hp": 1800, "attack": 16, "defense": 12, "move_speed": 0.52, "gold_drop": 190, "leak_damage": 3, "is_boss": True, "phases": [{"hp_threshold": 0.7, "summon_id": "siege_crawler", "summon_count": 2}, {"hp_threshold": 0.42, "shield_hp": 420, "speed_modifier": -0.22}, {"hp_threshold": 0.17, "speed_modifier": 0.38, "summon_id": "repair_beetle", "summon_count": 4}]},
    {"id": "boss_swarmcore", "name": "群巢核心", "hp": 1950, "attack": 15, "defense": 9, "move_speed": 0.9, "gold_drop": 210, "leak_damage": 3, "is_boss": True, "phases": [{"hp_threshold": 0.76, "summon_id": "broodling", "summon_count": 3}, {"hp_threshold": 0.46, "shield_hp": 260, "speed_modifier": -0.1}, {"hp_threshold": 0.2, "speed_modifier": 0.55, "summon_id": "broodling", "summon_count": 5}]},
    {"id": "boss_singularity", "name": "奇点王座", "hp": 2200, "attack": 19, "defense": 14, "move_speed": 0.62, "gold_drop": 250, "leak_damage": 3, "is_boss": True, "phases": [{"hp_threshold": 0.72, "summon_id": "null_drone", "summon_count": 3}, {"hp_threshold": 0.44, "shield_hp": 520, "speed_modifier": -0.2}, {"hp_threshold": 0.16, "speed_modifier": 0.5, "summon_id": "phase_wisp", "summon_count": 8}]},
]


def _svg_color(hex_color: str) -> str:
    return hex_color if hex_color.startswith("#") else "#" + hex_color


def _svg_doc(body: str, defs: str = "") -> str:
    return "<svg xmlns='http://www.w3.org/2000/svg' width='512' height='512' viewBox='0 0 512 512'><defs>%s</defs><g>%s</g></svg>" % (defs, body)


def _glow(cx: int, cy: int, radius: int, color: str) -> str:
    return "<circle cx='%d' cy='%d' r='%d' fill='%s' opacity='.2' filter='url(#blur)'/>" % (cx, cy, radius, _svg_color(color))


def _poly(points: list[tuple[int, int]], fill: str, stroke: str = "#07111F", width: int = 10) -> str:
    p = " ".join("%d,%d" % xy for xy in points)
    return "<polygon points='%s' fill='%s' stroke='%s' stroke-width='%d' stroke-linejoin='round'/>" % (p, fill, stroke, width)


def _enemy_svg(eid: str) -> str:
    colors = {"volt_mite": "#F6B94C", "razorback": "#C475FF", "crystal_guard": "#55D6FF", "broodling": "#E970D0", "phase_wisp": "#B184FF", "sunskipper": "#F5C55B", "null_drone": "#FF6E6E", "siege_crawler": "#E6845A", "repair_beetle": "#55E0A0", "mirror_hydra": "#F58BBA", "boss_warden": "#FF4F61", "boss_siren": "#B66CFF", "boss_colossus": "#FF9B55", "boss_swarmcore": "#76E3A7", "boss_singularity": "#E3F4FF"}
    accent = colors[eid]
    boss = eid.startswith("boss_")
    flying = eid in {"phase_wisp", "sunskipper", "null_drone", "boss_siren"}
    body = _glow(256, 252, 120 if boss else 78, accent)
    if eid in {"volt_mite", "broodling"}:
        body += _poly([(256, 92), (355, 184), (334, 330), (256, 396), (178, 330), (157, 184)], "#364358")
        body += "<path d='M185 177L157 352M256 177V352M327 177L355 352' stroke='%s' stroke-width='10'/><circle cx='256' cy='220' r='34' fill='#08111D' stroke='%s' stroke-width='8'/><circle cx='256' cy='220' r='12' fill='#FFF'/><circle cx='164' cy='228' r='17' fill='%s'/><circle cx='348' cy='228' r='17' fill='%s'/>" % (accent, accent, accent, accent)
    elif eid in {"razorback", "siege_crawler", "repair_beetle", "mirror_hydra"}:
        body += _poly([(107, 285), (145, 166), (226, 109), (341, 137), (412, 250), (355, 355), (185, 372)], "#485367", width=13)
        body += "<path d='M132 165L377 151M120 208L397 196M124 252L385 242M150 299L360 286' stroke='#AEBBC8' stroke-width='8' opacity='.8'/><polygon points='198,185 261,148 329,190 301,274 215,275' fill='#111B2A' stroke='%s' stroke-width='8'/><circle cx='190' cy='236' r='16' fill='%s'/><circle cx='256' cy='236' r='16' fill='%s'/><circle cx='322' cy='236' r='16' fill='%s'/>" % (accent, accent, accent, accent)
    elif eid in {"crystal_guard", "sunskipper"}:
        body += _poly([(256, 78), (386, 192), (339, 356), (173, 356), (126, 192)], "#254767", width=12)
        body += "<polygon points='256,112 352,203 317,320 195,320 160,203' fill='#0E1F33' stroke='%s' stroke-width='7'/><path d='M165 199H347' stroke='#CFF6FF' stroke-width='7'/><circle cx='256' cy='239' r='31' fill='%s' stroke='#EEFCFF' stroke-width='6'/>" % (accent, accent)
    elif flying:
        body += _poly([(213, 188), (89, 126), (46, 218), (190, 258)], "#3F4E6B", width=8) + _poly([(299, 188), (423, 126), (466, 218), (322, 258)], "#3F4E6B", width=8)
        body += "<ellipse cx='256' cy='256' rx='63' ry='112' fill='#101A2B' stroke='%s' stroke-width='10'/><path d='M95 147L186 222M417 147L326 222' stroke='%s' stroke-width='8'/><circle cx='256' cy='228' r='25' fill='%s'/><circle cx='256' cy='228' r='11' fill='#FFF'/>" % (accent, accent, accent)
    else:
        body += "<circle cx='256' cy='256' r='144' fill='#314058' stroke='%s' stroke-width='12'/><circle cx='256' cy='256' r='83' fill='#0D1727' stroke='#BCC9D5' stroke-width='6'/><circle cx='256' cy='256' r='38' fill='%s'/><circle cx='256' cy='256' r='14' fill='#FFF'/>" % (accent, accent)
    if boss:
        body += "<path d='M66 160A190 190 0 0 1 446 160M66 352A190 190 0 0 0 446 352' fill='none' stroke='%s' stroke-width='13'/><path d='M86 256H426' stroke='#D9E8F4' stroke-width='5' opacity='.7'/>" % accent
        for angle in range(0, 360, 60):
            r = math.radians(angle)
            x, y = int(256 + math.cos(r) * 190), int(256 + math.sin(r) * 190)
            body += "<circle cx='%d' cy='%d' r='12' fill='%s'/>" % (x, y, accent)
    return _svg_doc(body, "<filter id='blur'><feGaussianBlur stdDeviation='24'/></filter>")


def _tower_head_svg(tid: str, level: int) -> str:
    colors = {"arc": "#4DD7FF", "bastion": "#FF9C52", "tempest": "#A786FF", "frostline": "#75F0E8", "chrono": "#FFD166"}
    accent = colors[tid]
    body = _glow(256, 236, 115 if level >= 3 else 82, accent)
    if tid == "arc":
        body += "<rect x='120' y='146' width='272' height='184' rx='35' fill='#141F30' stroke='#CEDAE4' stroke-width='8'/><rect x='152' y='174' width='208' height='128' rx='22' fill='#8999AA' stroke='#2C3C4F' stroke-width='7'/><path d='M157 238H355' stroke='%s' stroke-width='15'/><circle cx='256' cy='231' r='30' fill='#091422' stroke='%s' stroke-width='8'/><path d='M160 177A98 98 0 0 1 352 177' fill='none' stroke='%s' stroke-width='14'/>" % (accent, accent, accent)
    elif tid == "bastion":
        body += "<path d='M132 318L152 143H360L382 318Z' fill='#141F30' stroke='#CEDAE4' stroke-width='8'/><rect x='164' y='164' width='184' height='128' rx='20' fill='#8999AA' stroke='#2F3F52' stroke-width='8'/><circle cx='256' cy='215' r='37' fill='#101A2A' stroke='%s' stroke-width='9'/><rect x='247' y='%d' width='18' height='110' fill='#8999AA' stroke='#CEDAE4' stroke-width='5'/><ellipse cx='256' cy='%d' rx='26' ry='20' fill='#122036' stroke='%s' stroke-width='7'/>" % (accent, 82 - level * 7, 83 - level * 7, accent)
    elif tid == "tempest":
        bolts = "".join("<path d='M256 237L%d %d' stroke='%s' stroke-width='8'/>" % (int(256 + math.cos(math.radians(a)) * (118 + level * 12)), int(237 + math.sin(math.radians(a)) * (118 + level * 12)), accent) for a in range(0, 360, 45))
        body += "<ellipse cx='256' cy='237' rx='138' ry='106' fill='#141F30' stroke='#CEDAE4' stroke-width='8'/><polygon points='256,108 315,218 256,190 197,218' fill='%s' stroke='#EBF6FF' stroke-width='5'/>%s<circle cx='256' cy='237' r='30' fill='#0C192A' stroke='%s' stroke-width='7'/>" % (accent, bolts, accent)
    elif tid == "frostline":
        body += "<path d='M108 285L166 147H344L404 285L344 340H166Z' fill='#141F30' stroke='#CEDAE4' stroke-width='8'/><polygon points='256,113 300,222 256,331 212,222' fill='%s' stroke='#EBFFFF' stroke-width='7'/><path d='M174 222H338' stroke='#EEFFFF' stroke-width='9'/>" % accent
        if level >= 2:
            body += "<path d='M148 185L364 259' stroke='%s' stroke-width='6'/>" % accent
        if level >= 3:
            body += "<path d='M148 259L364 185' stroke='%s' stroke-width='6'/>" % accent
    else:
        body += "<ellipse cx='256' cy='238' rx='143' ry='113' fill='#141F30' stroke='#CEDAE4' stroke-width='8'/><ellipse cx='256' cy='240' rx='88' ry='62' fill='#8999AA' stroke='#324256' stroke-width='8'/><ellipse cx='256' cy='245' rx='43' ry='43' fill='#0F1A2A' stroke='%s' stroke-width='9'/><path d='M180 230A78 85 0 0 1 332 230' fill='none' stroke='%s' stroke-width='11'/><path d='M143 165A114 130 0 0 1 369 165' fill='none' stroke='%s' stroke-width='%d'/>" % (accent, accent, accent, 5 + level * 3)
    for i in range(level):
        body += "<circle cx='%d' cy='352' r='7' fill='%s'/>" % (230 + i * 22, accent)
    return _svg_doc(body, "<filter id='blur'><feGaussianBlur stdDeviation='24'/></filter>")


def _tower_full_svg(tid: str) -> str:
    # A separate full-card icon is used by the codex; the in-battle renderer layers the head on tower_pad.
    return _tower_head_svg(tid, 1)


def _rgba(hex_color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    value = hex_color.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha)


def _raster(w: int = 512, h: int = 512) -> bytearray:
    return bytearray(w * h * 4)


def _blend(p: bytearray, w: int, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    h = len(p) // (w * 4)
    if not (0 <= x < w and 0 <= y < h):
        return
    i = (y * w + x) * 4
    sa = c[3] / 255.0
    da = p[i + 3] / 255.0
    oa = sa + da * (1.0 - sa)
    if oa <= 0:
        return
    for k in range(3):
        p[i + k] = int((c[k] * sa + p[i + k] * da * (1.0 - sa)) / oa)
    p[i + 3] = int(oa * 255)


def _circle(p: bytearray, w: int, cx: float, cy: float, r: float, c: tuple[int, int, int, int], width: float = 0.0) -> None:
    h = len(p) // (w * 4)
    for y in range(max(0, int(cy - r - 1)), min(h, int(cy + r + 2))):
        for x in range(max(0, int(cx - r - 1)), min(w, int(cx + r + 2))):
            d = math.hypot(x - cx, y - cy)
            if (width <= 0 and d <= r) or (width > 0 and abs(d - r) <= width * 0.5):
                _blend(p, w, x, y, c)


def _line(p: bytearray, w: int, a: tuple[float, float], b: tuple[float, float], c: tuple[int, int, int, int], width: float = 1.0) -> None:
    steps = max(1, int(math.dist(a, b) * 2))
    for i in range(steps + 1):
        t = i / steps
        _circle(p, w, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, width * 0.5, c)


def _polygon(p: bytearray, w: int, points: list[tuple[float, float]], c: tuple[int, int, int, int]) -> None:
    h = len(p) // (w * 4)
    for y in range(max(0, int(min(y for _, y in points))), min(h, int(max(y for _, y in points)) + 1)):
        xs: list[float] = []
        for i, a in enumerate(points):
            b = points[(i + 1) % len(points)]
            if (a[1] <= y < b[1]) or (b[1] <= y < a[1]):
                xs.append(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]))
        xs.sort()
        for x0, x1 in zip(xs[::2], xs[1::2]):
            for x in range(max(0, int(x0)), min(w, int(x1) + 1)):
                _blend(p, w, x, y, c)


def _ellipse(p: bytearray, w: int, box: tuple[int, int, int, int], c: tuple[int, int, int, int], width: int = 0) -> None:
    x0, y0, x1, y1 = box
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    rx, ry = max(1.0, (x1 - x0) * 0.5), max(1.0, (y1 - y0) * 0.5)
    for y in range(max(0, y0 - 1), min(len(p) // (w * 4), y1 + 2)):
        for x in range(max(0, x0 - 1), min(w, x1 + 2)):
            q = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if (width <= 0 and q <= 1.0) or (width > 0 and abs(math.sqrt(max(q, 0.0)) - 1.0) <= width / max(rx, ry)):
                _blend(p, w, x, y, c)


def _png(path: Path, w: int, h: int, pixels: bytearray) -> None:
    import struct
    import zlib
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * w * 4 : (y + 1) * w * 4])
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(data)


def _silhouette(src: bytearray, w: int = 512, h: int = 512) -> bytearray:
    out = bytearray(len(src))
    for i in range(0, len(src), 4):
        alpha = src[i + 3]
        if alpha > 24:
            out[i : i + 4] = bytes((18, 24, 38, 255))
    # Cyan edge pixels make locked entries readable against the codex background.
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            i = (y * w + x) * 4
            if out[i + 3] != 0:
                continue
            near = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if out[(ny * w + nx) * 4 + 3] != 0:
                    near = True
                    break
            if near:
                out[i : i + 4] = bytes((0, 229, 255, 210))
    return out


def _raster_enemy(eid: str) -> bytearray:
    p = _raster()
    accent_hex = {"volt_mite": "#F6B94C", "razorback": "#C475FF", "crystal_guard": "#55D6FF", "broodling": "#E970D0", "phase_wisp": "#B184FF", "sunskipper": "#F5C55B", "null_drone": "#FF6E6E", "siege_crawler": "#E6845A", "repair_beetle": "#55E0A0", "mirror_hydra": "#F58BBA", "boss_warden": "#FF4F61", "boss_siren": "#B66CFF", "boss_colossus": "#FF9B55", "boss_swarmcore": "#76E3A7", "boss_singularity": "#E3F4FF"}[eid]
    a = _rgba(accent_hex)
    dark, metal, light = _rgba("#07111F"), _rgba("#485367"), _rgba("#B9C7D4")
    boss = eid.startswith("boss_")
    flying = eid in {"phase_wisp", "sunskipper", "null_drone", "boss_siren"}
    for rr in range(90 if boss else 65, 4, -9):
        _circle(p, 512, 256, 252, rr, (a[0], a[1], a[2], max(0, 2 + (90 if boss else 65) - rr)))
    if eid in {"volt_mite", "broodling"}:
        pts = [(256, 92), (355, 184), (334, 330), (256, 396), (178, 330), (157, 184)]
        _polygon(p, 512, pts, dark); _line(p, 512, pts[0], pts[1], light, 12); _polygon(p, 512, [(x * .94 + 256 * .06, y * .94 + 256 * .06) for x, y in pts], metal)
        for x, x2 in ((185, 157), (256, 256), (327, 355)):
            _line(p, 512, (x, 177), (x2, 352), a, 10)
        _circle(p, 512, 256, 220, 34, dark, 8); _circle(p, 512, 256, 220, 12, _rgba("#FFFFFF")); _circle(p, 512, 164, 228, 17, a); _circle(p, 512, 348, 228, 17, a)
    elif eid in {"razorback", "siege_crawler", "repair_beetle", "mirror_hydra"}:
        pts = [(107, 285), (145, 166), (226, 109), (341, 137), (412, 250), (355, 355), (185, 372)]
        _polygon(p, 512, pts, dark); _line(p, 512, pts[0], pts[1], light, 14); _polygon(p, 512, [(x * .96 + 256 * .04, y * .96 + 256 * .04) for x, y in pts], metal)
        for y in (165, 208, 252, 299): _line(p, 512, (132, y), (377, y - 14), light, 8)
        _polygon(p, 512, [(198, 185), (261, 148), (329, 190), (301, 274), (215, 275)], dark); _circle(p, 512, 190, 236, 16, a); _circle(p, 512, 256, 236, 16, a); _circle(p, 512, 322, 236, 16, a)
    elif eid in {"crystal_guard", "sunskipper"}:
        pts = [(256, 78), (386, 192), (339, 356), (173, 356), (126, 192)]
        _polygon(p, 512, pts, dark); _polygon(p, 512, [(256, 112), (352, 203), (317, 320), (195, 320), (160, 203)], _rgba("#254767")); _line(p, 512, (165, 199), (347, 199), _rgba("#CFF6FF"), 7); _circle(p, 512, 256, 239, 31, a, 6)
    elif flying:
        _polygon(p, 512, [(213, 188), (89, 126), (46, 218), (190, 258)], metal); _polygon(p, 512, [(299, 188), (423, 126), (466, 218), (322, 258)], metal); _ellipse(p, 512, (193, 146, 319, 370), dark, 10); _line(p, 512, (95, 147), (186, 222), a, 8); _line(p, 512, (417, 147), (326, 222), a, 8); _circle(p, 512, 256, 228, 25, a); _circle(p, 512, 256, 228, 11, _rgba("#FFFFFF"))
    else:
        _circle(p, 512, 256, 256, 144, metal, 12); _circle(p, 512, 256, 256, 83, dark, 6); _circle(p, 512, 256, 256, 38, a); _circle(p, 512, 256, 256, 14, _rgba("#FFFFFF"))
    if boss:
        _circle(p, 512, 256, 256, 190, a, 13); _line(p, 512, (86, 256), (426, 256), _rgba("#D9E8F4", 180), 5)
        for angle in range(0, 360, 60):
            r = math.radians(angle); _circle(p, 512, 256 + math.cos(r) * 190, 256 + math.sin(r) * 190, 12, a)
    return p


def _raster_tower(tid: str, level: int, full: bool = False) -> bytearray:
    p = _raster()
    accent = _rgba({"arc": "#4DD7FF", "bastion": "#FF9C52", "tempest": "#A786FF", "frostline": "#75F0E8", "chrono": "#FFD166"}[tid])
    dark, metal, light = _rgba("#141F30"), _rgba("#8999AA"), _rgba("#CEDAE4")
    for rr in range(90 if level >= 3 else 65, 4, -9): _circle(p, 512, 256, 236, rr, (accent[0], accent[1], accent[2], max(0, 2 + (90 if level >= 3 else 65) - rr)))
    if full:
        _polygon(p, 512, [(72, 420), (98, 322), (414, 322), (440, 420)], _rgba("#172437")); _line(p, 512, (76, 420), (436, 420), light, 10); _line(p, 512, (108, 385), (404, 385), accent, 9)
    if tid == "arc":
        _polygon(p, 512, [(120, 330), (120, 146), (392, 146), (392, 330)], dark); _polygon(p, 512, [(152, 302), (152, 174), (360, 174), (360, 302)], metal); _line(p, 512, (180, 238), (332, 238), accent, 15); _circle(p, 512, 256, 231, 30, dark, 8); _circle(p, 512, 256, 231, 9, accent); _circle(p, 512, 256, 158, 98, accent, 12)
    elif tid == "bastion":
        _polygon(p, 512, [(132, 318), (152, 143), (360, 143), (382, 318)], dark); _polygon(p, 512, [(164, 292), (164, 164), (348, 164), (348, 292)], metal); _circle(p, 512, 256, 215, 37, dark, 9); _line(p, 512, (256, 82 - level * 7), (256, 191), metal, 18); _circle(p, 512, 256, 83 - level * 7, 20, accent, 7)
    elif tid == "tempest":
        _ellipse(p, 512, (118, 133, 394, 344), dark, 8); _polygon(p, 512, [(256, 108), (315, 218), (256, 190), (197, 218)], accent)
        for angle in range(0, 360, 45):
            r = math.radians(angle); _line(p, 512, (256 + math.cos(r) * 60, 237 + math.sin(r) * 60), (256 + math.cos(r) * (118 + level * 12), 237 + math.sin(r) * (118 + level * 12)), accent, 8)
        _circle(p, 512, 256, 237, 30, dark, 7)
    elif tid == "frostline":
        _polygon(p, 512, [(108, 285), (166, 147), (344, 147), (404, 285), (344, 340), (166, 340)], dark); _polygon(p, 512, [(256, 113), (300, 222), (256, 331), (212, 222)], accent); _line(p, 512, (174, 222), (338, 222), _rgba("#EEFFFF"), 9)
        if level >= 2: _line(p, 512, (148, 185), (364, 259), accent, 6)
        if level >= 3: _line(p, 512, (148, 259), (364, 185), accent, 6)
    else:
        _ellipse(p, 512, (113, 125, 399, 350), dark, 8); _ellipse(p, 512, (168, 178, 344, 302), metal, 8); _circle(p, 512, 256, 245, 43, dark, 9); _circle(p, 512, 256, 245, 16, accent); _circle(p, 512, 256, 236, 78, accent, 5 + level * 3)
    for i in range(level): _circle(p, 512, 230 + i * 22, 352, 7, accent)
    return p


def _write_art() -> None:
    ENEMIES_DIR.mkdir(parents=True, exist_ok=True)
    TOWERS_DIR.mkdir(parents=True, exist_ok=True)
    for item in ENEMIES:
        pixels = _raster_enemy(item["id"])
        _png(ENEMIES_DIR / f"{item['id']}.png", 512, 512, pixels)
        _png(ENEMIES_DIR / f"{item['id']}_silhouette.png", 512, 512, _silhouette(pixels))
    for item in TOWERS:
        tid = item["id"]
        full = _raster_tower(tid, 1, True)
        _png(TOWERS_DIR / f"{tid}.png", 512, 512, full)
        _png(TOWERS_DIR / f"{tid}_silhouette.png", 512, 512, _silhouette(full))
        for level, suffix in ((1, "head"), (2, "head_l2"), (3, "head_l3")):
            _png(TOWERS_DIR / f"{tid}_{suffix}.png", 512, 512, _raster_tower(tid, level))


def _append_unique(items: list, additions: list[dict]) -> list:
    by_id = {str(x.get("id", "")): x for x in additions}
    out: list[dict] = []
    for item in items:
        item_id = str(item.get("id", ""))
        if item_id in by_id:
            merged = dict(item)
            merged.update(by_id.pop(item_id))
            out.append(merged)
        else:
            out.append(item)
    out.extend(by_id.values())
    return out


def _tower_balance() -> list[dict]:
    def branches(a: dict, b: dict, c: dict, d: dict, e: dict, f: dict) -> dict:
        return {"branch_a": {"name": a["name"], "tip": a["tip"], "level_2": b, "level_3": c}, "branch_b": {"name": d["name"], "tip": d["tip"], "level_2": e, "level_3": f}}

    towers = [
        {"id": "arc", "name": "弧光线圈", "build_cost": 185, "hits_flying": True, "prefer_flying": True, "range_cells": 1.8, "hp": 96, "defense": 1, "level_1": {"attack": 16.0, "attack_speed": 3.6, "crit_rate": 0.06, "crit_damage": 1.6, "max_targets": 2, "aoe_range_cells": 0.0, "split_shots": 2}, "branches": branches({"name": "多节点", "tip": "电弧跳得更远"}, {"attack": 19.0, "attack_speed": 3.8, "crit_rate": 0.08, "crit_damage": 1.7, "max_targets": 4, "aoe_range_cells": 0.0, "split_shots": 4, "range_bonus_cells": 0.15, "buff_nearby": 0.0}, {"attack": 25.0, "attack_speed": 4.1, "crit_rate": 0.1, "crit_damage": 1.9, "max_targets": 5, "aoe_range_cells": 0.3, "split_shots": 5, "range_bonus_cells": 0.3, "buff_nearby": 0.0}, {"name": "过载", "tip": "电弧更疼但更慢"}, {"attack": 26.0, "attack_speed": 2.7, "crit_rate": 0.16, "crit_damage": 2.0, "max_targets": 2, "aoe_range_cells": 0.0, "split_shots": 2, "range_bonus_cells": 0.0, "buff_nearby": 0.0}, {"attack": 39.0, "attack_speed": 3.0, "crit_rate": 0.22, "crit_damage": 2.3, "max_targets": 3, "aoe_range_cells": 0.6, "split_shots": 3, "range_bonus_cells": 0.15, "buff_nearby": 0.0})},
        {"id": "bastion", "name": "堡垒炮", "build_cost": 225, "hits_flying": False, "range_cells": 2.35, "hp": 145, "defense": 3, "level_1": {"attack": 58.0, "attack_speed": 0.62, "crit_rate": 0.1, "crit_damage": 1.9, "max_targets": 1, "aoe_range_cells": 0.0, "armor_pierce": 0.15}, "branches": branches({"name": "穿甲芯", "tip": "打穿重甲"}, {"attack": 72.0, "attack_speed": 0.66, "crit_rate": 0.12, "crit_damage": 2.1, "max_targets": 1, "aoe_range_cells": 0.0, "armor_pierce": 0.42, "range_bonus_cells": 0.0, "buff_nearby": 0.0}, {"attack": 94.0, "attack_speed": 0.72, "crit_rate": 0.16, "crit_damage": 2.35, "max_targets": 1, "aoe_range_cells": 0.5, "armor_pierce": 0.62, "range_bonus_cells": 0.2, "buff_nearby": 0.0}, {"name": "震荡弹", "tip": "命中溅射减速"}, {"attack": 62.0, "attack_speed": 0.58, "crit_rate": 0.08, "crit_damage": 1.85, "max_targets": 2, "aoe_range_cells": 1.3, "slow_on_hit": 0.16, "range_bonus_cells": 0.0, "buff_nearby": 0.0}, {"attack": 82.0, "attack_speed": 0.64, "crit_rate": 0.11, "crit_damage": 2.05, "max_targets": 3, "aoe_range_cells": 1.7, "slow_on_hit": 0.24, "range_bonus_cells": 0.15, "buff_nearby": 0.0})},
        {"id": "tempest", "name": "风暴塔", "build_cost": 215, "hits_flying": True, "prefer_flying": True, "range_cells": 2.0, "hp": 105, "defense": 1, "level_1": {"attack": 34.0, "attack_speed": 1.05, "crit_rate": 0.06, "crit_damage": 1.7, "max_targets": 8, "aoe_range_cells": 1.9, "slow_on_hit": 0.08}, "branches": branches({"name": "雷云", "tip": "范围更大"}, {"attack": 39.0, "attack_speed": 1.12, "crit_rate": 0.08, "crit_damage": 1.8, "max_targets": 10, "aoe_range_cells": 2.3, "slow_on_hit": 0.12, "range_bonus_cells": 0.15, "buff_nearby": 0.0}, {"attack": 52.0, "attack_speed": 1.2, "crit_rate": 0.12, "crit_damage": 2.0, "max_targets": 12, "aoe_range_cells": 2.8, "slow_on_hit": 0.2, "range_bonus_cells": 0.3, "buff_nearby": 0.0}, {"name": "雷矛", "tip": "集中打穿目标"}, {"attack": 52.0, "attack_speed": 0.78, "crit_rate": 0.12, "crit_damage": 2.0, "max_targets": 4, "aoe_range_cells": 1.1, "slow_on_hit": 0.06, "range_bonus_cells": 0.0, "buff_nearby": 0.0}, {"attack": 76.0, "attack_speed": 0.84, "crit_rate": 0.18, "crit_damage": 2.3, "max_targets": 5, "aoe_range_cells": 1.4, "slow_on_hit": 0.1, "range_bonus_cells": 0.2, "buff_nearby": 0.0})},
        {"id": "frostline", "name": "冻结棱枪", "build_cost": 195, "hits_flying": True, "range_cells": 2.1, "hp": 100, "defense": 0, "level_1": {"attack": 13.0, "attack_speed": 3.8, "crit_rate": 0.03, "crit_damage": 1.5, "max_targets": 2, "aoe_range_cells": 0.0, "slow_on_hit": 0.42, "shield_pierce": 0.15}, "branches": branches({"name": "冰幕", "tip": "减速覆盖更多目标"}, {"attack": 16.0, "attack_speed": 4.0, "crit_rate": 0.05, "crit_damage": 1.6, "max_targets": 4, "aoe_range_cells": 0.4, "slow_on_hit": 0.48, "range_bonus_cells": 0.15, "buff_nearby": 0.0}, {"attack": 23.0, "attack_speed": 4.4, "crit_rate": 0.08, "crit_damage": 1.8, "max_targets": 6, "aoe_range_cells": 0.8, "slow_on_hit": 0.58, "range_bonus_cells": 0.3, "buff_nearby": 0.0}, {"name": "棱刺", "tip": "减速同时破盾"}, {"attack": 22.0, "attack_speed": 2.9, "crit_rate": 0.1, "crit_damage": 1.9, "max_targets": 2, "aoe_range_cells": 0.0, "slow_on_hit": 0.58, "shield_pierce": 0.42, "range_bonus_cells": 0.0, "buff_nearby": 0.0}, {"attack": 34.0, "attack_speed": 3.2, "crit_rate": 0.14, "crit_damage": 2.1, "max_targets": 3, "aoe_range_cells": 0.45, "slow_on_hit": 0.62, "shield_pierce": 0.68, "range_bonus_cells": 0.15, "buff_nearby": 0.0})},
        {"id": "chrono", "name": "时序中继", "build_cost": 205, "hits_flying": True, "range_cells": 1.5, "hp": 88, "defense": 0, "level_1": {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0, "crit_damage": 1.0, "max_targets": 0, "aoe_range_cells": 0.0, "buff_nearby": 0.24, "range_bonus_cells": 0.15}, "branches": branches({"name": "加速场", "tip": "邻塔射速更高"}, {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0, "crit_damage": 1.0, "max_targets": 0, "aoe_range_cells": 0.0, "buff_nearby": 0.32, "range_bonus_cells": 0.2}, {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0, "crit_damage": 1.0, "max_targets": 0, "aoe_range_cells": 0.0, "buff_nearby": 0.42, "range_bonus_cells": 0.3}, {"name": "折射场", "tip": "邻塔射程更远"}, {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0, "crit_damage": 1.0, "max_targets": 0, "aoe_range_cells": 0.0, "buff_nearby": 0.2, "range_bonus_cells": 0.55}, {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0, "crit_damage": 1.0, "max_targets": 0, "aoe_range_cells": 0.0, "buff_nearby": 0.18, "range_bonus_cells": 0.9})},
    ]
    branch_names = {
        "arc": ("chain", "overload"),
        "bastion": ("pierce", "impact"),
        "tempest": ("cloud", "lance"),
        "frostline": ("field", "shard"),
        "chrono": ("haste", "refraction"),
    }
    for tower in towers:
        names = branch_names.get(str(tower.get("id", "")), ("branch_a", "branch_b"))
        tower["branches"] = {names[0]: tower["branches"]["branch_a"], names[1]: tower["branches"]["branch_b"]}
    return towers


def _update_json() -> None:
    enemies_path = ROOT / "data" / "enemies.json"
    towers_path = ROOT / "data" / "towers.json"
    balance_path = ROOT / "data" / "combat_balance.json"
    enemies = json.loads(enemies_path.read_text(encoding="utf-8"))
    towers = json.loads(towers_path.read_text(encoding="utf-8"))
    balance = json.loads(balance_path.read_text(encoding="utf-8"))
    enemies_path.write_text(json.dumps(_append_unique(enemies, ENEMIES), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    towers_path.write_text(json.dumps(_append_unique(towers, TOWERS), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    balance["enemies"] = _append_unique(balance.get("enemies", []), ENEMY_BALANCE)
    balance["towers"] = _append_unique(balance.get("towers", []), _tower_balance())
    balance_path.write_text(json.dumps(balance, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    _update_json()
    _write_art()
    print("Added %d enemies, %d towers and generated PNG assets." % (len(ENEMIES), len(TOWERS)))


if __name__ == "__main__":
    main()
