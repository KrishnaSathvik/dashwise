"""Other common ways carmakers draw or spell the same lights. Used only to train the finder, never shown in the app.
Pictures named mdi come from Material Design Icons (Apache 2.0), read from node_modules/@mdi/svg."""
import os, re, sys, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '../art'))
from shape import *
import signs as S0
from signs import CAR, LAMP, SIDE_CAR, KEY, OFF, bang, off_under, topcar, beams, wave, pump, drop, waves, LOW, ARCS, TRI, star
import resvg_py, numpy as np, cv2

MDI = os.environ.get('MDI', '/tmp/npm/node_modules/@mdi/svg/svg')
mdi_map = {'car-light-fog': 'fog', 'car-light-dimmed': 'low', 'car-light-high': 'high', 'car-parking-lights': 'side', 'car-brake-abs': 'abs', 'car-brake-alert': 'brake',
  'car-brake-parking': 'park', 'car-brake-hold': 'hold', 'car-cruise-control': 'cruise', 'gas-station': 'fuel', 'wiper-wash': 'washer', 'wiper-wash-alert': 'washer', 'coolant-temperature': 'temp',
  'car-traction-control': 'slip', 'car-battery': 'charge', 'engine': 'engine', 'engine-outline': 'engine', 'oil': 'oil', 'oil-level': 'oil', 'seatbelt': 'belt', 'airbag': 'airbag', 'car-tire-alert': 'tire',
  'steering': 'steeringAssist', 'snowflake': 'ice', 'turtle': 'limited', 'wrench': 'service', 'wrench-outline': 'service', 'alert-outline': 'master', 'alert': 'master', 'coffee': 'attention', 'power-plug': 'plug',
  'truck-trailer': 'trailer', 'lightning-bolt': 'regenLimited', 'battery-low': 'batteryLow', 'car-key': 'security', 'car-light-alert': 'headlightFault', 'key-wireless': 'key', 'lightbulb-alert-outline': 'bulb', 'cog': 'gearbox'}

words = {'brake': ['BRAKE'], 'park': ['PARK'], 'abs': ['ABS'], 'hold': ['HOLD', 'AUTO|HOLD'], 'steering': ['EPS', 'STEER|ING', 'P/S'], 'slip': ['VSA', 'VSC', 'ESC', 'VDC', 'TRAC'], 'slipOff': ['ESC|OFF', 'VSC|OFF', 'VDC|OFF', 'TRAC|OFF'],
  'tire': ['TPMS'], 'airbag': ['AIRBAG', 'AIR|BAG', 'SRS'], 'passengerAirbag': ['PASSENGER|AIRBAG|OFF', 'PASS AIR BAG|OFF', 'SIDE|AIRBAG|OFF'], 'cruise': ['CRUISE', 'CRUISE|MAIN'], 'engine': ['CHECK|ENGINE', 'CHECK'],
  'gearbox': ['AT|TEMP', 'CVT', 'TRANS|TEMP'], 'service': ['SERVICE', 'MAINT|REQD'], 'awd': ['4WD', 'AWD|LOCK', '4H', '4HI'], 'fourLow': ['4L', '4LO', '4WD|LOW'], 'eco': ['ECON', 'ECO|MODE'], 'cruiseSet': ['SET'], 'ready': ['READY'], 'evMode': ['EV', 'EV|MODE'],
  'sport': ['SPORT', 'S'], 'snow': ['SNOW'], 'blindSpotOn': ['BSM'], 'charge': ['CHARGE'], 'oil': ['OIL'], 'washer': ['WASHER'], 'security': ['SECURITY'], 'rearCrossOff': ['RCTA|OFF'], 'emergencyBrakeOff': ['AEB|OFF', 'PCS|OFF'], 'laneAssist': ['LKAS']}

V = {}   # art -> list of shapes
def add(k, *s): V.setdefault(k, []).extend(s)
def lines(txt, wght, wdth):
    out = Shape(); y = 0
    for t in txt.split('|'):
        s = T(t, 60, wght=wght, wdth=wdth); out = out + s.move(-s.box[2]/2, y); y += 76
    return out
for k, l in words.items():
    for t in l:
        for w, d in ((800, 100), (600, 80), (700, 122)): add(k, lines(t, w, d))
add('hold', S0.art['holdLetter'][0], S0.art['holdWord'][0])

L1 = S('M98 432L133.500 396V415.500H169V446.500H133.500V467Z', 11); LF = P('M92 432L138 384V412H176V452H138V480Z')
add('turn', L1, L1.flip(0), LF, LF.flip(0), L1, L1.flip(0), LF, LF.flip(0), LF + LF.flip(200))
engine_f = P('M130 107H158L172 85H304L316 109H345V131H358V113H373V253H358V233H344V268H197L173 242H130Z') + R(208, 62, 78, 14) + R(243, 62, 12, 30) + R(104, 137, 13, 80) + R(110, 168, 25, 14)
engine_o = from_svg(S0.A['engine']['body'])
add('engine', engine_f, engine_f - P('M250 118L205 188H238L222 240L278 164H243L262 118Z'), engine_o + T('CHECK', 44).fit(242, 178, h=40), engine_f - T('CHECK', 44).fit(242, 178, h=40),
    engine_o + T('CHECK', 52).fit(242, 306, h=46), S('M60 90H86V70H150L170 94H206V74H226V164H206V146H190V176H110L86 150H60ZM100 70V52M80 52H136M44 88V146', 13))
bat = lambda h, w: S(f'M7 24H203V{h}H7Z', w) + R(30, 4, 40, 20) + R(140, 4, 40, 20)
mp = R(36, 66, 46, 12) + R(130, 66, 46, 12) + R(147, 49, 12, 46)
add('charge', bat(136, 14) + mp, bat(130, 9) + mp, (R(0, 20, 210, 122, 6) + R(28, 0, 44, 24) + R(138, 0, 44, 24)) - mp.move(0, 8), bat(150, 18) + mp.move(0, 8))
def tall(h, w, m=1): return S(f'M7 26H183V{h}H7Z', w) + R(26, 4, 34, 24) + R(130, 4, 34, 24) + R(34, 62, 34*m, 11) + R(118, 62, 38*m, 11) + R(118+19*m-6, 62-14*m, 12, 11+28*m)
add('charge', tall(166, 14), tall(190, 15), tall(160, 11, .7), S('M10 30H40V12H66V30H124V12H150V30H180V150H10Z', 12) + R(34, 62, 32, 10) + R(122, 62, 34, 10) + R(134, 50, 10, 34))
can = P('M107 75L150 91V99.500H206L214 110L283 85.500Q290 84 294 88L299 95L293 104L288 98L273 103L231 155H137V124L97 109Z')
dr = P('M291 110C289 121 283 129 283 137A8.300 8.300 0 0 0 299.600 137C299.600 129 293 121 291 110Z'); knob = R(158, 79, 36, 11.5, 2) + R(170, 88, 11, 14)
add('oil', can + knob + dr, can + knob, from_svg(S0.A['oil']['body']) - R(280, 106, 30, 60), from_svg(S0.A['oil']['body']) + S('M97 176C115 162 132 190 150 176S185 162 203 176S238 190 256 176S285 162 300 176', 9),
    S('M112 84L150 104H206L286 82L228 156H146V106', 11) + dr + knob, can + knob + dr.scale(1.5, cx=291, cy=125))
def br(w1, w2, inner): return ring(0, 0, 57, w1) + arc(0, 0, 80, 130, 230, w2) + arc(0, 0, 80, -50, 50, w2) + inner
add('brake', br(9, 9, bang(0, -34, 34, 11)), br(16, 14, bang(0, -36, 36, 18)), ring(0, 0, 57, 14) + bang(0, -36, 36, 17), br(11, 11, bang(0, -40, 40, 14)))
add('park', br(9, 9, T('P', 62, wght=600).fit(3, 0, h=62)), br(15, 13, T('P', 66).fit(3, 0, h=66)), ring(0, 0, 57, 13) + T('P', 66).fit(3, 0, h=66), br(12, 11, T('P', 66).fit(3, 0, h=66)) + bang(108, -60, 60, 16))
for wd, wg, h in ((75, 700, 44), (85, 800, 46), (100, 600, 36)): add('abs', br(9, 9, T('ABS', 40, wght=wg, wdth=wd).fit(0, 0, h=h)))
def wavy(x, s=1, w=13): return S(f'M{x} 0C{x+34*s} 14 {x+34*s} 34 {x} 46S{x-34*s} 80 {x} 96', w, 'round')
caro = CAR.fit(75, 45, h=100)
thin = P('M0 0C40 6 58 22 34 32C10 40 -22 42 -28 58C-32 74 -14 88 0 98C-30 92 -52 76 -44 54C-36 36 2 34 14 24C22 16 12 8 0 0Z')
s2 = caro + thin.move(40, 106) + thin.move(112, 106); s3 = caro + wavy(38).move(0, 104) + wavy(112).move(0, 104); s4 = caro + wavy(38, -1).move(0, 104) + wavy(112, -1).move(0, 104)
zig = P('M0 0C52 10 70 26 58 42C48 56 -6 54 -14 68C-20 80 6 88 40 100C-14 98 -52 84 -48 64C-44 44 10 44 20 34C28 24 14 14 0 0Z')
wide = P('M34 0H116L134 38H150V54H140V92H122V80H28V92H10V54H0V38H16ZM44 12L32 38H118L106 12Z', True)
wide2 = S('M34 6H116L132 44H18Z', 10, 'butt', 'round') + P('M8 44H142V88H120V76H30V88H8Z') - C(28, 60, 7) - C(122, 60, 7)
for c0 in (wide, wide2, CAR.fit(75, 45, h=92)):
    for z in (zig, thin.scale(1.2), P('M10 0L46 22L-8 46L34 74L10 78L-36 46L18 24L-6 6Z')): add('slip', c0 + z.move(28, 104) + z.move(112, 104)); add('slipOff', off_under(c0 + z.move(28, 104) + z.move(112, 104), 8, 42))
s5 = CAR.fit(75, 45, h=100).rot(-14, 75, 45) + thin.move(30, 106) + thin.move(96, 106)
add('slip', s2, s3, s4, s5, S('M75 -20L160 128H-10Z', 12, 'butt', 'round') + arc(75, 70, 104, -40, 60, 12) + arc(75, 70, 104, 130, 230, 12) + bang(75, 28, 104, 15), TRI + CAR.fit(100, 118, w=62) + S('M78 158L70 164M126 158L118 164', 8))
add('slipOff', *[off_under(x, 10, 44) for x in (s2, s3, s5)], T('OFF', 44).fit(75, -34, h=40) + s2)
hs = S('M40 6C8 50 0 100 22 146H138C160 100 152 50 120 6', 15, 'butt', 'round')
for teeth in (4, 5): add('tire', hs + join(*[R(24+i*112/teeth+4, 150, 112/teeth-8, 18) for i in range(teeth)]) + bang(80, 22, 124, 17))
add('tire', S('M46 4C10 40 6 96 34 140H126C154 96 150 40 114 4', 10) + bang(80, 20, 116, 13) + R(30, 144, 100, 10), hs + bang(80, 22, 124, 17) + S('M20 164L30 152M50 166L56 152M80 166V152M110 166L104 152M140 164L130 152', 10))
d1 = topcar(100, 100, 190); add('door', d1 + S('M62 84L16 122', 15, 'round') + S('M138 84L184 122', 15, 'round'), d1 + S('M62 84L16 122', 15, 'round'), d1 + S('M138 84L184 122', 15, 'round'), SIDE_CAR + S('M96 80V140', 6),
    S('M72 12H128L140 60V150L128 190H72L60 150V60Z', 11) + S('M64 62H136M66 146H134', 9) + S('M56 80L14 118', 13, 'round') + S('M144 80L186 118', 13, 'round'))
bod = P('M62 60H122C142 62 148 78 148 98V150H36V98C36 78 42 62 62 60Z')
add('belt', C(92, 26, 25) + (bod - S('M40 150L132 58', 11)), C(92, 26, 25) + (bod - S('M34 128L138 62', 12)) + S('M12 176L58 158H128L174 176', 12), C(92, 26, 25) + S('M42 150V98C42 78 52 68 66 68H118C132 68 142 78 142 98V150', 12) + S('M40 158L136 74', 12),
    C(92, 26, 25) + (bod - S('M36 74L148 128', 11)), C(92, 26, 24) + bod + S('M20 160L170 40', 12))
seat = P('M118 58C134 58 142 72 138 88L126 132H92L98 82C100 66 108 58 118 58Z') + P('M92 122L126 122L96 160L62 190L48 176L78 150Z') + P('M100 150L126 140L138 190H120Z')
add('airbag', C(50, 62, 42) + C(126, 34, 19) + seat, C(54, 70, 38) + C(120, 32, 18) + seat.move(-4, 0) + S('M120 80L164 58', 13, 'round'), ring(52, 64, 36, 11) + C(126, 34, 19) + seat)
add('passengerAirbag', C(50, 62, 42) + C(126, 34, 19) + seat + S('M10 8L170 190', 12) + T('OFF', 50).fit(90, 230, h=46), T('PASS AIR BAG', 30).fit(80, -24, h=26) + C(50, 62, 42) + C(126, 34, 19) + seat + T('OFF', 50).fit(250, 90, h=50))
def chassis(k):
    s = S('M0 0H72M0 150H72M36 0V150', 11) + join(*[R(x-8, y-22, 16, 44, 4) for x in (0, 72) for y in (0, 150)])
    return s + {0: C(36, 75, 14), 1: S('M22 61L50 89M50 61L22 89', 10), 2: S('M22 136L50 164M50 136L22 164', 10)}[k]
add('awd', chassis(0), chassis(1), chassis(2), chassis(0)); add('fourLow', chassis(1) + T('LOW', 40).fit(36, 210, h=36))
add('master', P('M100 10L196 176H4Z') - bang(100, 62, 158, 20), S('M100 16L186 164H14Z', 9, 'butt', 'round') + bang(100, 62, 146, 12), C(100, 100, 92) - bang(100, 44, 156, 22), S('M100 14L190 170H10Z', 17, 'butt', 'round') + bang(100, 60, 150, 18))
tm = R(-10, 0, 20, 96, 10) + C(0, 106, 19) + R(0, 14, 40, 11) + R(0, 40, 40, 11) + R(0, 66, 40, 11)
wv = lambda y, w=12: S(f'M-90 {y}C-75 {y-14} -60 {y-14} -45 {y}S-15 {y+14} 0 {y}S30 {y-14} 45 {y}S75 {y+14} 90 {y}', w)
add('temp', tm + wv(140), tm + wv(150) + S('M-84 112C-70 100 -56 100 -42 112S-30 120 -26 118M84 112C70 100 56 100 42 112S30 120 26 118', 11), tm + wv(128) + wv(152))
ws = S('M12 84C60 44 140 44 188 84L156 140C124 118 76 118 44 140Z', 11, 'butt', 'round')
dots = join(*[C(*pt(100+sx*34, 38, 34, a), 6.5) for sx in (-1, 1) for a in range(180, 361, 36)])
add('washer', ws + dots + join(*[C(100, y, 6.5) for y in (52, 70, 88, 106, 124)]), ws + dots + R(94, 40, 12, 100) + S('M40 104C56 94 70 112 86 102S116 94 130 104S150 108 160 100', 9), ws + S('M100 150V40M84 34C74 22 60 18 46 26M116 34C126 22 140 18 154 26', 11))
coil = lambda up: S('M4 40H30C56 40 58 78 42 78S30 40 56 40S86 78 72 78S58 40 84 40S114 78 100 78S86 40 112 40H138' if up else 'M4 78C30 78 60 20 40 14S30 78 66 78S96 20 78 14S66 78 104 78S132 20 114 14S104 78 140 78', 11)
heart = arc(40, 40, 26, 150, 390, 11) + arc(84, 40, 26, 150, 390, 11) + S('M18 52L48 88M62 52L38 88M62 52L90 88M106 52L80 88', 11)
add('glow', coil(True), coil(False), heart, S0.art['glow'][0].scale(1, -1))
add('waterFuel', pump.scale(1.6) + drop(170, 34, 58) + drop(210, 34, 58) + drop(190, 104, 58)); add('fuel', pump + poly([(96, 40), (120, 54), (96, 68)]), S('M10 6H54V96H10ZM4 96H60M18 18H46V42H18Z', 7) + S('M56 52H63Q69 52 69 58V76A7.500 7.500 0 0 0 84 76V32L68 14', 6), pump + T('E', 40).move(110, 30))
add('waterFuel', S('M10 10H130V60L104 96H36L10 60Z', 13, 'butt', 'round') + S('M10 40H130', 11) + R(62, 96, 16, 60), S('M20 10H120V76L96 100H44L20 76Z', 13) + S('M20 46H120', 11) + drop(70, 144, 54))
ln = S('M20 176L70 10', 13) + S('M180 176L130 10', 13); ld = S0.LANE.move(0, 0) + S0.LANE.flip(100)
add('lane', ln + CAR.fit(100, 126, w=84), ld, ln, ld + S0.WHEEL.fit(100, 120, h=80), ln + topcar(100, 104, 110), ln + S('M100 176V140M100 110V80M100 52V28', 10))
add('collision', P('M100 8L198 178H2Z') - CAR.fit(100, 126, w=78)); add('emergencyBrake', CAR.fit(60, 60, w=110) + star(150, 50, 40, 10), topcar(50, 60, 110, 90) + star(130, 60, 34) + topcar(210, 60, 110, 270), SIDE_CAR.scale(.8) + star(190, 70, 36, 10), CAR.fit(60, 60, w=110) + waves(60, 60, (70, 92), 0, 30, 12))
add('emergencyBrakeOff', off_under(SIDE_CAR.scale(.8) + star(190, 70, 36, 10)), off_under(CAR.fit(60, 60, w=110) + star(150, 50, 40, 10)))
add('blindSpot', CAR.fit(60, 60, w=100) + waves(60, 60, (66, 88), 30, 34, 12), topcar(40, 80, 140) + topcar(140, 80, 140) + waves(66, 80, (30,), 0, 40, 10), topcar(40, 80, 150) + waves(40, 120, (46, 66, 86), 20, 26, 11))
sc = P(S0.SIDE) + C(52, 129, 16) + C(156, 129, 16)
add('security', sc - KEY.scale(.5).move(60, 78), S0.CARLINE + S0.art['lock'][0].fit(128, 74, h=74), CAR.fit(100, 120, w=120) + KEY.fit(100, 30, w=100), S0.art['lock'][0])
add('service', S0.art['service'][0].flip(0), S('M20 0V30H44V0C66 14 70 44 48 60V170H16V60C-6 44 -2 14 20 0Z', 10).rot(60), sc - S0.art['service'][0].fit(104, 100, h=54))
add('steering', S0.WHEEL + T('!', 170).fit(120, 0, h=170), S0.WHEEL3 + bang(120, -90, 90, 26), ring(0, 0, 84, 14) + S('M-78 0H78M0 0V80', 14) + C(0, 0, 22) + bang(116, -84, 84, 20))
add('steeringAssist', S0.WHEEL, ring(0, 0, 84, 14) + S('M-78 0H78M0 0V80', 14) + C(0, 0, 24)); add('ice', S0.art['ice'][0].scale(.8).rot(30), S0.art['ice'][0].scale(.7) + bang(90, -70, 70, 18))
add('gearbox', (S0.cog(78) - C(0, 0, 56)) + S0.THERMO.fit(4, 0, h=78), S0.cog(70, n=8) - bang(0, -44, 44, 20)); add('high', S('M91 80H163M91 106H156M91 134H156M91 160H163', 12) + LAMP); add('low', LAMP + beams([(163, 82), (156, 108), (156, 136), (163, 160)], 24), LAMP + beams([(158, 90), (153, 120), (156, 150)], 22))
add('fogRear', LAMP.flip(140) + join(*[S(f'M{x} {y}H200', 9) for x, y in [(121, 80), (127, 107), (127, 133), (121, 160)]]) + wave(165, 9)); add('fog', LAMP + beams([(160, 80), (155, 106), (155, 132), (160, 158)], 22, 84) + wave(121, 10), LAMP + beams([(158, 84), (153, 117), (156, 150)], 0, 84) + wave(119))
add('cruise', S0.gauge(), S0.gauge() + S0.ARROW.flip(112)); add('cruiseFollow', CAR.fit(60, 60, w=110) + S0.gauge().fit(150, 110, h=100), SIDE_CAR.scale(.7) + S0.gauge().fit(190, 70, h=100), CAR.fit(100, 40, w=110) + S('M60 100H140M44 130H156M28 160H172', 14))
add('hillDescent', SIDE_CAR.scale(.8).rot(-18).move(10, 50) + S('M0 176L196 112', 13)); add('eco', S0.art['ecoGood'][0], S0.art['ecoGood'][0] + T('ECO', 1)); add('exhaustFilter', S('M46 14H166V118H46Z', 11) + S('M0 66H40M172 66H212', 13) + S0.dots)
add('limited', S0.art['limited'][0].flip(0), ring(100, 90, 128, 11) + S0.art['limited'][0]); add('autoStop', arc(0, 0, 78, 20, 330, 12) + poly([(58, -60), (96, -34), (52, -14)]) + T('A', 72).fit(0, 0, h=76), S0.AS.flip(0) - C(0, 0, 60) + T('A', 72).fit(0, 0, h=72))
add('autoStop', arc(0, 0, 78, 100, 400, 13) + poly([(34, 34), (84, 40), (44, 84)]) + T('A', 72).fit(0, 0, h=76), arc(0, 0, 78, 60, 360, 13) + T('A', 72, wght=600).fit(0, 0, h=70) + poly([(52, -2), (104, -2), (78, 34)]))
add('electric', CAR.fit(70, 60, w=130) + bang(168, 0, 120, 20), sc - bang(110, 58, 120, 16), S('M10 40C40 0 130 0 160 40V110H10Z', 12) + bang(85, 22, 100, 15)); add('batteryLow', S0.BAT() + bang(85, 20, 76, 14)); add('plug', S0.art['plug'][0].flip(0), S0.art['plug'][0].rot(-45, 80, 80))
add('attention', S0.art['attention'][0].flip(80)); add('evMode', CAR.fit(60, 50, w=100) + T('EV', 60).fit(60, 140, h=54)); add('pedals', C(70, 70, 66) - P('M52 20H88V60L104 100C104 116 60 120 48 108Z'))

SKIP = {'micOn', 'sentry', 'brakePedal', 'signs', 'camera', 'fuses', 'locationShared', 'noSignal', 'lock', 'gear', 'manualGears', 'normal', 'individual', 'absWord', 'brakeWord', 'parkWord', 'holdWord', 'holdLetter', 'ecoGood', 'shiftUp', 'carAhead', 'fuelCap'}
ARTS = sorted(k for k in S0.art if k not in SKIP)


def mask(shape, n=256):
    """Coverage picture, longest side n - 32, 16 px of air around."""
    x0, y0, x1, y1 = shape.box; s = (n-32) / max(x1-x0, y1-y0)
    e = emit(shape.tf(s, 0, 0, s, -x0*s, -y0*s))
    w, h = int(e['w'])+32, int(e['h'])+32
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"><rect width="{w}" height="{h}"/><path transform="translate(16 16)" d="{e["d"]}" fill="#fff"/></svg>'
    return cv2.imdecode(np.frombuffer(bytes(resvg_py.svg_to_bytes(svg_string=svg)), np.uint8), 0)


def mdi(name):
    f = f'{MDI}/{name}.svg'
    return P(re.search(r' d="([^"]+)"', open(f).read()).group(1)) if os.path.exists(f) else None


def library():
    lib = {k: [mask(S0.art[k][0])] * 1 for k in ARTS}
    for k, l in V.items(): assert k in lib, k; lib[k] += [mask(s) for s in l]
    for n, k in mdi_map.items():
        s = mdi(n)
        if s: lib[k].append(mask(s))
        if n == 'car-light-fog' and s: lib['fogRear'].append(mask(s.flip(0)))
        if n == 'car-traction-control' and s: lib['slipOff'].append(mask(off_under(s.scale(8), 8, 50)))
    return lib


if __name__ == '__main__':
    lib = library(); print(len(ARTS), 'arts', sum(map(len, lib.values())), 'pictures')
    C0 = 24; cells = [(k, m) for k in ARTS for m in lib[k]]
    W = np.zeros(((len(cells)//C0+1)*88, C0*80), np.uint8)
    for i, (k, m) in enumerate(cells):
        s = 64/max(m.shape); t = cv2.resize(m, None, fx=s, fy=s, interpolation=cv2.INTER_AREA); y, x = i//C0*88, i % C0*80
        W[y:y+t.shape[0], x:x+t.shape[1]] = t; cv2.putText(W, k[:12], (x, y+78), 0, .33, 200, 1)
    cv2.imwrite(sys.argv[1] if len(sys.argv) > 1 else 'library.png', W)
