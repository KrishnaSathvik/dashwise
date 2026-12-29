"""Every dashboard drawing. Standard shapes (ISO 2575 style), drawn by us in one weight on a grid about 200 wide."""
import json, math, os
from shape import *

A = json.load(open(os.path.join(HERE, 'approved.json')))
art, same = {}, {}
for k, v in A.items():
    x, y, w, h = v['vb']; art[k] = (from_svg(v['body']), (x, y, x+w, y+h))
def add(k, s): art[k] = (s, None)

# ---------- parts used more than once
CAR = from_svg('<path fill-rule="evenodd" d="M197 93H256C269 95 277 108 281 122H292C301 123 301 142 290 143H288C288 158 285 170 281 184V205Q281 208 278 208H255Q252 208 252 205V186H198V205Q198 208 195 208H174Q171 208 171 205V184C167 170 164 158 164 143H158C150 142 150 123 160 122H172C176 108 184 95 197 93ZM187 132H265C263 121 260 113 252 111H200C192 113 189 121 187 132Z"/>')
LAMP = S('M183 67H205C246 67 278 92 278 120S246 173 205 173H183C171 140 171 100 183 67Z', 11.5, 'butt', 'round')
bang = lambda x, y0, y1, w=17: R(x-w/2, y0, w, (y1-y0)*.68, w*.32) + R(x-w/2, y1-(y1-y0)*.23, w, (y1-y0)*.23, w*.32)
OFF = from_svg(A['slipOff']['body']) & R(100, 740, 300, 80)
def off_under(s, gap=12, h=38):
    x0, y0, x1, y1 = s.box
    return s + OFF.fit((x0+x1)/2, y1+gap+h/2, h=h)

def topcar(cx, cy, h, rot=0):
    """Car from above, nose up."""
    b = P('M30 6C40 1 70 1 80 6C90 11 94 24 95 40V160C95 180 90 192 80 196C68 200 42 200 30 196C20 192 15 180 15 160V40C16 24 20 11 30 6Z')
    b = b + P('M17 66L2 74V83L17 79ZM93 66L108 74V83L93 79Z')
    b = b - P('M26 78C42 66 68 66 84 78L77 100C64 95 46 95 33 100Z') - P('M33 158C46 163 64 163 77 158L82 174C68 181 42 181 28 174Z')
    return b.move(-55, -100).scale(h/200).rot(rot).move(cx, cy)

def star(cx, cy, r, rot=0, k=.38):
    """Impact burst: uneven five points so it reads as a hit, not a rating star."""
    out = (1, .92, .98, .90, 1.04); off = (0, 3, -4, 4, -2)
    return poly([pt(cx, cy, r*out[i//2] if i % 2 == 0 else r*k, -90+rot+i*36+(off[i//2] if i % 2 == 0 else 0)) for i in range(10)])

WHEEL = from_svg('<circle cx="185" cy="137" r="85" stroke="currentColor" stroke-width="19"/><path d="M158 137C158 118 168 109 184 109S210 118 210 137L268 156L262 178L208 157Q200 162 184 162T160 157L112 178L104 156Z"/>').move(-185, -137)
WHEEL3 = join(ring(0, 0, 85, 19), P('M-30 -14Q-28 -22 -20 -22H20Q28 -22 30 -14L78 -12V12L32 18Q24 34 11 40V78H-11V40Q-24 34 -32 18L-78 12V-12Z'))
def waves(cx, cy, rs, mid, half, w): return join(*[arc(cx, cy, r, mid-half, mid+half, w, 'round') for r in rs])

# side view of a car, nose to the left, 200 wide, wheels on y=140
SIDE = 'M10 120V108C10 94 18 88 34 85L62 80L88 55C93 50 98 48 106 48H142C150 48 155 50 160 55L178 78L186 80C195 83 198 90 198 100V120C198 126 195 128 190 128H180A24 24 0 0 0 132 128H76A24 24 0 0 0 28 128H18C13 128 10 126 10 120Z'
SIDE_CAR = P(SIDE) - P('M80 80L99 61Q102 58 107 58H118V80ZM127 58H140Q146 58 150 62L164 80H127Z') + C(52, 129, 16) + C(156, 129, 16)
KEY = join(R(2, 32, 122, 17, 3), P('M14 40H26V66H14ZM36 40H48V60H36Z')) + (R(112, 8, 74, 64, 18) - R(150, 28, 20, 24, 7))
THERMO = join(R(-11, 0, 22, 104, 11), C(0, 112, 21), R(0, 20, 42, 12), R(0, 46, 42, 12), R(0, 72, 42, 12))

# ---------- lights
beams = lambda ys, dy, x0=93: join(*[S(f'M{x} {y-dy/2}L{x0} {y+dy/2}', 11.5) for x, y in ys])
LOW = LAMP + beams([(163, 74), (156, 98), (153, 121), (156, 144), (163, 167)], 17)
add('low', LOW)
wave = lambda x, w=11.5: S(f'M{x} 57C{x+15} 71 {x+15} 85 {x} 99S{x-15} 127 {x} 141S{x+15} 169 {x} 183', w, 'round')
add('fog', LAMP + beams([(158, 84), (153, 117), (156, 150)], 15, 84) + wave(119))
add('fogRear', LAMP.flip(140) + join(*[S(f'M{x} {y}H192', 11.5) for x, y in [(123, 84), (127, 120), (123, 156)]]) + wave(161))
add('headlightFault', LOW + bang(308, 67, 173, 19))
add('bulb', S('M78 150V136C62 126 50 108 50 88A50 50 0 0 1 150 88C150 108 138 126 122 136V150', 12.5, 'butt', 'round') + R(71, 157, 58, 12, 4) + R(80, 176, 40, 12, 5) + bang(100, 57, 128, 15)
    + S('M100 24V4M145 43L159 29M55 43L41 29M164 88H184M36 88H16', 12.5, 'round'))
for k in ['highAutoWait']: same[k] = 'highAuto'

# ---------- triangles
TRI = S('M100 18L188 170H12Z', 14, 'butt', 'round')
add('master', TRI + R(91.5, 66, 17, 56, 6) + C(100, 142, 10))
same['takeOver'] = 'master'
add('collision', S('M100 8L194 170H6Z', 13, 'butt', 'round') + CAR.fit(100, 122, w=84))

# ---------- airbags
rider = from_svg(A['airbag']['body']) - C(182.5, 1372, 46)
bag = ring(182.5, 1372, 41, 10) + (S('M150 1339L215 1405M215 1339L150 1405', 10) & C(182.5, 1372, 43))
add('passengerAirbag', T('OFF', 64).move(-74, 1387) + rider + bag + T('2', 62).move(272, 1441))

# ---------- brakes
same |= {'brakeYellow': 'brake', 'parkFault': 'brake', 'holdReady': 'hold', 'holdFault': 'hold', 'steeringYellow': 'steering', 'tempCold': 'temp'}
ARCS = S('M599 1157A89 89 0 0 0 599 1305M695 1157A89 89 0 0 1 695 1305', 14, 'round')
add('holdLetter', ARCS.move(-647, -1231) + ring(0, 0, 57.5, 14) + T('H', 58, wdth=90).fit(0, 0, h=58))
same['cruiseHold'] = 'holdLetter'
add('brakeWord', T('BRAKE', 60)); add('parkWord', T('PARK', 60)); add('absWord', T('ABS', 80))

# ---------- crash help
def nose():  # front of a car facing right: windshield, hood, nose, wheel, sill
    return S('M6 56L38 86C58 86 76 92 84 104C90 114 90 122 86 130H76', 12, 'butt', 'round') + ring(53, 130, 17.5, 12) + S('M36 130H4', 12)
EB = nose() + nose().flip(106) + star(106, 40, 45, 12)
add('emergencyBrake', EB); add('emergencyBrakeOff', off_under(EB, 14, 40))
add('rearBrake', S('M4 44L52 47C74 49 92 58 104 74C112 86 112 104 106 120H88', 12.5, 'butt', 'round') + S('M4 80L46 82', 11) + ring(62, 122, 19, 12.5) + S('M43 122H4', 12.5)
    + star(134, 36, 38, 12) + S('M172 58L206 135H138Z', 12.5, 'butt', 'round'))
add('blindSpot', topcar(40, 72, 140) + waves(58, 112, (38, 59), 38, 32, 12) + topcar(156, 176, 118))
add('carAhead', topcar(60, 42, 84) + waves(60, 150, (22, 40, 58), 270, 40, 11) + topcar(60, 208, 124))
add('safetyOn', topcar(100, 104, 124) + waves(100, 104, (78, 98), 270, 34, 12) + waves(100, 104, (78, 98), 90, 34, 12) + waves(100, 104, (60, 80), 0, 30, 12) + waves(100, 104, (60, 80), 180, 30, 12))
same['safetyFault'] = 'safetyOn'

# ---------- lanes and steering
def head_at(cx, cy, r, a, long, half):
    """Arrow head on the end of a clockwise arc."""
    x, y = pt(cx, cy, r, a); t = math.radians(a+90)
    return poly([(x+long*math.cos(t), y+long*math.sin(t)), (x+half*math.cos(t+1.571), y+half*math.sin(t+1.571)), (x-half*math.cos(t+1.571), y-half*math.sin(t+1.571))])
def dashed(x0, y0, x1, y1, parts, w): return join(*[S(f'M{x0+(x1-x0)*a} {y0+(y1-y0)*a}L{x0+(x1-x0)*b} {y0+(y1-y0)*b}', w) for a, b in parts])
LANE = dashed(8, 172, 62, 10, [(0, .3), (.40, .66), (.76, 1)], 14)
add('lane', LANE + LANE.flip(100) + CAR.fit(100, 124, w=98))
same |= {'laneFault': 'lane', 'laneReady': 'lane'}
add('laneAssist', ring(100, 100, 92, 12.5) + arc(100, 100, 66, 118, 242, 12.5) + arc(100, 100, 66, -62, 62, 12.5) + topcar(100, 100, 122))
same['proPilot'] = 'laneAssist'
add('steeringAssist', WHEEL3)
FIST = lambda: join(*[S(f'M{a} {b}L{c} {d}', 17, 'round') for a, b, c, d in [(-112, -40, -72, -30), (-114, -20, -70, -12), (-113, 0, -70, 5), (-108, 19, -72, 21)]])
HALO = lambda: join(*[S(f'M{a} {b}L{c} {d}', 29, 'round') for a, b, c, d in [(-112, -40, -72, -30), (-108, 19, -72, 21)]])
arm = P('M-113 -48C-128 -44 -133 -30 -133 -12V26C-133 44 -142 60 -160 78L-130 106C-108 84 -98 62 -98 30C-104 20 -108 0 -113 -48Z')
HAND = FIST() + arm
CUT = join(*[S(f'M{a} {b}L{c} {d}', 27, 'round') for a, b, c, d in [(-112, -40, -72, -30), (-114, -20, -70, -12), (-113, 0, -70, 5), (-108, 19, -72, 21)]]) + arm
add('handsOn', (WHEEL3 - CUT - CUT.flip(0)) + HAND + HAND.flip(0))
G0 = (112, 112)
def gauge():
    s = arc(*G0, 74, 140, 400, 13.5)
    s = s + arc(*G0, 66, 140, 150, 29) + arc(*G0, 66, 390, 400, 29)
    for a in (205, 270, 335): s = s + S('M%f %fL%f %f' % (*pt(*G0, 74, a), *pt(*G0, 52, a)), 12)
    return s + C(*G0, 14) + S('M%f %fL%f %f' % (*G0, *pt(*G0, 47, 232)), 12, 'round')
ARROW = S('M2 6L36 35', 15) + poly([(56, 53), (18, 48), (46, 16)])
add('cruise', gauge() + ARROW)
same |= {'cruiseReady': 'cruise', 'cruiseFault': 'cruise'}
ROAD = S('M56 88L6 186', 13) + S('M144 88L194 186', 13)
add('cruiseFollow', CAR.fit(100, 40, w=92) + ROAD + S('M76 110H124', 13) + S('M66 136H134', 13) + S('M54 163H146', 14))
same['cruiseGap'] = 'cruiseFollow'
add('hillDescent', SIDE_CAR.scale(.82).rot(-20).move(12, 52) + S('M0 176L196 104.500', 13) + P('M0 190H196V120Z'))

# ---------- doors and lids
add('door', topcar(100, 100, 190) + S('M62 84L16 122', 15, 'round') + S('M138 84L184 122', 15, 'round') + S('M62 122L22 154', 13, 'round') + S('M138 122L178 154', 13, 'round'))
cutlid = P('M158 40H210V102H170Z'); cuthood = P('M0 60H70V100H0Z')
add('trunk', (SIDE_CAR - P('M164 60H210V99H172Z')) + S('M166 66L196 20', 14, 'round'))
add('hood', (SIDE_CAR - P('M0 60H60L66 99H0Z')) + S('M66 82L22 26', 14, 'round'))
add('lock', (S('M66 92V62A34 34 0 0 1 134 62V92', 17)) + (R(40, 88, 120, 96, 12) - C(100, 128, 13) - R(94, 130, 12, 32, 5)))
OUT = 'M10 124C8 96 16 86 38 81L66 75L92 34C98 26 106 22 116 22H160C170 22 177 25 183 32L212 74C240 80 248 90 246 124Q246 128 242 128H221A23 23 0 0 0 175 128H83A23 23 0 0 0 37 128H14Q10 128 10 124Z'
CARLINE = S(OUT, 11.5, 'butt', 'round')
MINIKEY = R(0, 13, 78, 11, 2) + P('M8 20H17V37H8ZM24 20H33V33H24Z') + (R(68, 0, 42, 37, 11) - R(88, 12, 11, 13, 4))
add('security', CARLINE + MINIKEY.move(76, 56))
add('keyMissing', KEY)

# ---------- gears, drive
def cog(r=84, w=15, n=8, tooth=(34, 24)):
    s = C(0, 0, r)
    for i in range(n): s = s + P(f'M{-tooth[0]/2} {-r+6}L{-tooth[0]/2+5} {-r-tooth[1]+6}H{tooth[0]/2-5}L{tooth[0]/2} {-r+6}Z').rot(i*360/n)
    return s
add('gearbox', cog(78) - C(0, 0, 60) + bang(0, -42, 42, 19))
add('gear', ring(0, 0, 0.01, 0.01) + (R(0, 0, 150, 150, 26) - R(13, 13, 124, 124, 14)) + T('P').fit(77, 75, h=86))
add('manualGears', T('M', 100))
UP = P('M52 0L104 62H72V150H32V62H0Z')
add('shiftUp', UP + UP.scale(1, -1, cy=75).move(128, 0))
add('awd', T('AWD', 90)); add('fourLow', T('4LO', 90))
add('eco', T('ECO', 90)); add('sport', T('SPORT', 70)); add('snow', T('SNOW', 70)); add('normal', T('NORMAL', 60)); add('individual', T('INDIVIDUAL', 50))
add('ready', T('READY', 70)); add('evMode', T('EV', 100))
AS = arc(0, 0, 78, -38, 268, 14.5) + poly([(-6, -106), (40, -78), (-6, -50)]) + T('A', wght=700).fit(0, 0, h=72)
add('autoStop', AS); add('autoStopOff', off_under(AS, 14, 46))
same |= {'autoStopWait': 'autoStop', 'autoStopFault': 'autoStop'}

# ---------- fluids, weather, exhaust
add('washer', S('M12 84C60 44 140 44 188 84L156 140C124 118 76 118 44 140Z', 13, 'butt', 'round') + R(93.5, 34, 13, 122, 0) + C(100, 162, 12)
    + S('M84 30C74 18 62 14 50 16M34 24C28 30 25 38 24 48', 12, 'round') + S('M116 30C126 18 138 14 150 16M166 24C172 30 175 38 176 48', 12, 'round'))
pump = from_svg(A['fuel']['body'])
cap = (C(0, 0, 40) - (R(-7.5, -62, 15, 124) & (C(0, 0, 28))) - C(0, 0, 0.01))
add('fuelCap', pump.scale(1.5).move(0, 8) + (C(196, 92, 45) - (C(196, 92, 33) - R(186, 40, 20, 104))) + arc(196, 92, 64, -152, -58, 12) + head_at(196, 92, 64, -58, 34, 22))
flake = S('M0 0V-86M0 -52L-25 -76M0 -52L25 -76', 13, 'round')
add('ice', join(*[flake.rot(i*60) for i in range(6)]) + poly([pt(0, 0, 24, 30+60*i) for i in range(6)]))
same['batteryCold'] = 'ice'
trail = [(t*9.2 + 33*math.sin(t), 74+38*math.cos(t)) for t in [math.pi*(i*6/96) for i in range(97)]]
def smooth(p): return f'M{p[0][0]} {p[0][1]}' + ''.join(f'Q{p[i][0]} {p[i][1]} {(p[i][0]+p[i+1][0])/2} {(p[i][1]+p[i+1][1])/2}' for i in range(1, len(p)-1)) + f'L{p[-1][0]} {p[-1][1]}'
add('glow', S(smooth([(trail[0][0]-52, trail[0][1])] + trail + [(trail[-1][0]+52, trail[-1][1])]), 13, 'butt', 'round'))
def drop(cx, cy, h): return P('M0 -58C-10 -28 -36 -8 -36 22A36 36 0 0 0 36 22C36 -8 10 -28 0 -58Z').scale(h/116).move(cx, cy)
add('waterFuel', S('M20 16H140V84L112 116H48L20 84Z', 13, 'butt', 'round') + S('M20 50H140', 12) + R(66, 0, 28, 14) + drop(56, 156, 48) + drop(104, 156, 48) + drop(80, 200, 48))
dots = join(*[C(x, y, 8.5) for x, y in [(74, 42), (106, 42), (138, 42), (90, 66), (122, 66), (74, 90), (106, 90), (138, 90)]])
add('exhaustFilter', S('M50 14H162L176 32V100L162 118H50L36 100V32Z', 13, 'butt', 'round') + dots + S('M0 66H36M176 66H212', 15))
liquid = 'M0 {0}C10 {1} 22 {1} 33 {0}S56 {2} 67 {0}S90 {1} 100 {0}S123 {2} 133 {0}S156 {1} 167 {0}'
add('exhaustFluid', drop(83, 34, 68) + S(liquid.format(92, 80, 104), 13, 'round') + T('DEF', 66).fit(83, 146, h=60))

# ---------- battery and electric drive
BAT = lambda w=170, h=96: S(f'M7 7H{w-7}V{h-7}H7Z', 14, 'butt', 'round') + R(w+4, h*.29, 13, h*.42, 3)
add('batteryLow', BAT() + R(24, 24, 26, 48, 2))
add('batteryHeat', BAT(170, 96).move(0, 74) + S('M46 58C32 42 60 28 46 10M85 58C71 42 99 28 85 10M124 58C110 42 138 28 124 10', 12.5, 'round') + S('M34 122H62', 13) + S('M122 108V136M108 122H136', 13))
add('regenLimited', P('M78 0L10 112H56L38 200L118 78H68L96 0Z'))
add('electric', CARLINE + bang(136, 42, 112, 17))
add('plug', P('M112 30H78C46 30 26 50 26 80S46 130 78 130H112Z') + R(118, 46, 48, 18, 4) + R(118, 96, 48, 18, 4) + S('M30 80C2 80 0 104 0 118C0 146 18 160 44 160H150', 14, 'round'))
same |= {k: 'plug' for k in ('plugFault', 'plugLoose', 'plugReady', 'plugWaiting')}
shell = P('M22 108C22 62 58 34 104 34S186 62 186 108Z')
seams = S('M70 34L82 66H126L138 34M82 66L58 108M126 66L150 108', 8)
add('limited', (shell - seams) + S('M16 118H190', 13, 'round') + P('M190 104C190 82 198 66 216 66C232 66 240 76 240 88C240 102 226 108 214 108L206 124H184Z') - C(222, 82, 5.5) + P('M44 122H80L74 152H48ZM126 122H162L160 152H134Z') + P('M24 112L-6 126L22 126Z'))

# ---------- small signs on the car's screen
add('service', (R(-14, -20, 28, 128, 13) + C(0, -48, 44) - P('M-17 -104H17V-52L0 -38L-17 -52Z') - C(0, 90, 7)).rot(42))
add('attention', (P('M20 66H136V118C136 144 120 158 98 158H58C36 158 20 144 20 118Z') + S('M134 80H148A19 19 0 0 1 148 122H132', 13)) + S('M6 176H150', 13, 'round') + S('M50 50C38 36 62 26 50 8M80 50C68 36 92 26 80 8M110 50C98 36 122 26 110 8', 11.5, 'round'))
add('parkingSensor', T('P', 118).move(0, 6) + waves(74, 65, (54, 77), 0, 38, 12.5) + S('M212 22L250 112H174Z', 13, 'butt', 'round'))
add('camera', P('M20 40H58L72 18H128L142 40H180Q194 40 194 54V148Q194 162 180 162H20Q6 162 6 148V54Q6 40 20 40Z') - C(100, 98, 43) + C(100, 98, 29))
add('fuses', S('M44 14H156Q160 14 160 18V76Q160 80 156 80H44Q40 80 40 76V18Q40 14 44 14Z', 12) + R(30, 8, 34, 78, 5) + R(136, 8, 34, 78, 5) + S('M0 47H32M168 47H200', 14) + S('M62 47C74 22 88 22 100 47S126 72 138 47', 10))
add('signs', S('M22 8H138Q146 8 146 16V168Q146 176 138 176H22Q14 176 14 168V16Q14 8 22 8Z', 13) + T('LIMIT', 28).fit(80, 48, w=100) + T('55', 72, wdth=88).fit(80, 118, w=98))
head = lambda x: R(x-25, 4, 50, 36, 13) + R(x-15, 36, 7, 18) + R(x+8, 36, 7, 18)
back = P('M34 50H98V120H10L16 66Q18 50 34 50Z')
add('seatRear', head(56) + head(150) + back + back.flip(103) + P('M4 128H202V146Q202 164 184 164H22Q4 164 4 146Z'))
add('trailer', (P('M18 12H168Q176 12 176 20V118H10V20Q10 12 18 12Z') - R(26, 28, 134, 60, 4) - C(94, 122, 28)) + C(94, 124, 19) + S('M172 110H226', 14) + R(214, 96, 14, 36, 3))
same |= {'trailerOff': 'trailer', 'trailerFault': 'trailer'}
add('micOn', C(0, 0, 40)); same['cabinCamera'] = 'micOn'
pin = P('M0 62C-20 34 -40 16 -40 -12A40 40 0 0 1 40 -12C40 16 20 34 0 62Z') - C(0, -12, 15)
halo = S('M0 62C-20 34 -40 16 -40 -12A40 40 0 0 1 40 -12C40 16 20 34 0 62Z', 22, 'butt', 'round') + (pin + C(0, -12, 16))
add('locationShared', (S('M22 8H104Q116 8 116 20V172Q116 184 104 184H22Q10 184 10 172V20Q10 8 22 8Z', 13) + R(48, 156, 30, 10, 5) - halo.move(116, 118)) + pin.move(116, 118))
bars = join(*[R(i*44, 130-h, 30, h, 3) for i, h in enumerate((34, 66, 98, 130))])
add('noSignal', bars - S('M-20 -9L186 146', 34) - R(130, 112, 40, 30) + S('M-4 4L166 130', 13, 'round'))

# ---------- more words and pictures seen on other cars
def two(a, b, h=56, gap=16):
    a, b = T(a, h), T(b, h); w = max(a.box[2], b.box[2])
    return a.move((w-a.box[2])/2, 0) + b.move((w-b.box[2])/2, h+gap)
add('mudSand', two('MUD', 'SAND')); add('rockDirt', two('ROCK', 'DIRT')); add('rearCrossOff', two('RCTA', 'OFF')); add('cruiseSet', T('SET', 80)); add('blindSpotOn', T('BSM', 80)); add('holdWord', T('HOLD', 60))
add('parkSensors', off_under(T('P', 104) + waves(64, 52, (54, 77, 100), 0, 38, 12.5), 16, 42))
add('parkBrakeOff', off_under(SIDE_CAR.scale(.86) + S('M250 84H206', 14) + poly([(184, 84), (212, 62), (212, 106)]), 14, 42))
shoe = P('M112 0H156V46Q156 58 162 66V88H44C22 88 20 66 38 60L80 50Q108 42 112 22Z')
add('pedals', shoe.rot(-14, 100, 60) + (R(8, 128, 74, 50, 9) - R(20, 140, 50, 6) - R(20, 158, 50, 6)) + (R(116, 116, 44, 74, 9) - R(127, 129, 22, 6) - R(127, 146, 22, 6) - R(127, 163, 22, 6)))
sitter = C(30, 15, 15) + (P('M16 36H44Q58 36 58 52V98H2V52Q2 36 16 36Z') - S('M4 88L50 32', 9))
add('beltRear', sitter + sitter.move(74, 0) + sitter.move(148, 0) + T('REAR', 42).fit(104, 136, h=42))
add('key', KEY + waves(150, 14, (30, 54), 270, 38, 12))
leaf = P('M4 118C-4 48 58 4 196 0C204 90 160 142 84 142C62 142 44 138 30 130L8 160L-6 150L14 122Z')
add('ecoGood', leaf - T('ECO', 44, wdth=90).move(38, 64))
add('sentry', ring(0, 0, 74, 15) + C(0, 0, 42))
# press the brake pedal: a shoe on a pedal, inside the brake ring
add('brakePedal', ring(100, 100, 88, 14) + (shoe.rot(-14, 100, 60).fit(106, 82, h=74) + R(46, 122, 84, 15, 7).rot(-14, 88, 130)))
