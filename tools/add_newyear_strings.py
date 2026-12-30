# -*- coding: utf-8 -*-
"""羊王(1.8.0。2027 年・未年のお正月の期間限定のボス)の文言を、Localizable.xcstrings の10言語に書き込む。何度流しても同じ結果。
使い方: python3 tools/add_newyear_strings.py
並びは L と同じ(de, en, es, fr, ja, ko, pt-BR, ru, zh-Hans, zh-Hant)"""
import json, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / 'DanmakuApp/Localizable.xcstrings'
L = ['de', 'en', 'es', 'fr', 'ja', 'ko', 'pt-BR', 'ru', 'zh-Hans', 'zh-Hant']

NAME = ['Schafkönig', 'Sheep King', 'Rey Carnero', 'Roi Bélier', '羊王', '양왕', 'Rei Carneiro', 'Король овец', '羊王', '羊王']
# 技の名前(並びは Pattern.sheep と同じ)
MOVES = {
    'sheepCount': ['Ein Schaf, zwei Schafe', 'One Sheep, Two Sheep', 'Una oveja, dos ovejas', 'Un mouton, deux moutons', '羊が一匹、羊が二匹',
                   '양 한 마리, 양 두 마리', 'Um carneirinho, dois carneirinhos', 'Одна овечка, две овечки', '一只羊,两只羊', '一隻羊,兩隻羊'],
    'sheepDoze': ['Stunde des Schlummers', 'Hour of Slumber', 'Hora del sopor', 'L’heure du somme', 'まどろみの刻',
                  '선잠의 시간', 'Hora do cochilo', 'Час дремоты', '打盹时刻', '打盹時刻'],
    'sheepFlip': ['Wahrtraum, Trugtraum', 'True Dream, False Dream', 'Sueño cierto, sueño falso', 'Rêve vrai, rêve faux', '正夢・逆夢',
                  '정몽·역몽', 'Sonho certo, sonho falso', 'Вещий сон, обманный сон', '正梦·逆梦', '正夢·逆夢'],
    'sheepClouds': ['Flauschiges Wolkenmeer', 'Fluffy Sea of Clouds', 'Mar de nubes esponjosas', 'Mer de nuages cotonneux', 'もこもこ雲海',
                    '몽실몽실 구름바다', 'Mar de nuvens fofas', 'Пушистое море облаков', '蓬松云海', '蓬鬆雲海'],
    'sheepOmen': ['Fuji, Falke, Aubergine', 'Fuji, Hawk, Eggplant', 'Fuji, halcón, berenjena', 'Fuji, faucon, aubergine', '一富士二鷹三茄子',
                  '후지산, 매, 가지', 'Fuji, falcão, berinjela', 'Фудзи, ястреб, баклажан', '一富士二鹰三茄子', '一富士二鷹三茄子'],
    'sheepKuji': ['Omikuji-Orakel', 'Fortune Slips', 'Omikuji de la fortuna', 'Omikuji, tirage du sort', 'おみくじ',
                  '오미쿠지', 'Omikuji da sorte', 'Омикудзи', '抽签', '抽籤'],
    'sheepMochi': ['Dehnbares Mochi', 'Stretchy Mochi', 'Mochi elástico', 'Mochi élastique', 'のびる餅',
                   '늘어나는 떡', 'Mochi elástico', 'Тягучее моти', '拉长的年糕', '拉長的年糕'],
    'sheepKoma': ['Kampfkreisel', 'Battling Tops', 'Peonzas de combate', 'Toupies de combat', '喧嘩独楽',
                  '싸움 팽이', 'Piões de batalha', 'Боевые волчки', '斗陀螺', '鬥陀螺'],
    'sheepRoll': ['Riesenkugel aus goldenem Vlies', 'Great Ball of Golden Fleece', 'Gran bola de vellocino', 'Grande boule de toison d’or', '金羊毛の大玉',
                  '황금 양털 큰 구슬', 'Grande bola de velo de ouro', 'Большой шар золотого руна', '金羊毛大球', '金羊毛大球'],
    'sheepDawn': ['Erster Sonnenaufgang', 'First Sunrise', 'Primer amanecer', 'Premier lever de soleil', '初日の出',
                  '새해 첫 해돋이', 'Primeiro nascer do sol', 'Первый рассвет', '新年日出', '新年日出'],
}
ORDER = ['sheepCount', 'sheepDoze', 'sheepFlip', 'sheepClouds', 'sheepOmen', 'sheepKuji', 'sheepMochi', 'sheepKoma', 'sheepRoll', 'sheepDawn']
SEP = [', ', ', ', ', ', ', ', '・', ', ', ', ', ', ', '、', '、']
TAIL = [
    '. Motive aus Neujahr und dem ersten Traum des Jahres: Kugeln, die sich nur bewegen, wenn du dich bewegst, Tag- und Nachtkugeln und ein Körper, der sich zur Kugel rollt. Wähle für jede Phase eine Gestalt; stärkere Gestalten machen die Techniken heftiger.',
    '. Themed on New Year and the first dream of the year: bullets that only move when you move, day and night bullets, and a body that curls up and rolls. Choose a form for each phase; stronger forms make every move fiercer.',
    '. Con motivos de Año Nuevo y del primer sueño del año: balas que solo avanzan cuando te mueves, balas de día y de noche, y un cuerpo que se hace bola y rueda. Elige una forma para cada fase; las más fuertes hacen más feroces las técnicas.',
    '. Sur le thème du Nouvel An et du premier rêve de l’année : des balles qui n’avancent que si vous bougez, des balles de jour et de nuit, et un corps qui se roule en boule. Choisissez une forme par phase ; les plus fortes rendent les techniques plus féroces.',
    '。お正月と初夢がモチーフ。自機が動いた分だけ進む弾、昼と夜で当たる弾が変わる技、丸まって転がる本体も。段階ごとに姿を選べて、強い姿ほど技が激しくなります。',
    '. 설날과 새해 첫 꿈이 모티프예요. 내가 움직인 만큼만 나아가는 탄, 낮과 밤에 따라 맞는 탄이 바뀌는 기술, 몸을 말아 굴러다니는 본체까지. 페이즈마다 모습을 고를 수 있고, 강한 모습일수록 기술이 격렬해져요.',
    '. Com temas de Ano Novo e do primeiro sonho do ano: balas que só andam quando você se move, balas de dia e de noite, e um corpo que vira bola e rola. Escolha uma forma para cada fase; as mais fortes deixam os golpes mais ferozes.',
    '. Мотивы Нового года и первого сна в году: пули, которые движутся только вместе с вами, дневные и ночные пули и тело, которое сворачивается в шар и катится. Выберите облик для каждой фазы; более сильный облик делает приёмы яростнее.',
    '。以新年与初梦为主题:只在你移动时才前进的子弹、昼夜切换命中的子弹,还有蜷成球滚动的本体。可为每个阶段选择形态,形态越强招式越猛烈。',
    '。以新年與初夢為主題:只在你移動時才前進的子彈、晝夜切換命中的子彈,還有蜷成球滾動的本體。可為每個階段選擇形態,形態越強招式越猛烈。',
]

TEXT = {
    # ---- ボス「羊王」(番号 15)
    'enemy.boss.15': NAME,
    'editor.pattern.bosssection.15': [
        'Schafkönig: Techniken (nur mit diesem Aussehen)', 'Sheep King moves (only with this look)', 'Rey Carnero: técnicas (solo con este aspecto)',
        'Roi Bélier : techniques (uniquement avec cet aspect)', '羊王の技(この見た目のときだけ)', '양왕의 기술 (이 모습일 때만)',
        'Rei Carneiro: golpes (só com este visual)', 'Король овец: приёмы (только с этим обликом)', '羊王的招式(仅限此外观)', '羊王的招式(僅限此外觀)',
    ],
    'shop.boss.15.desc': [
        'Schafkönig: 10 Techniken und 4 Gestalten', 'Sheep King — 10 moves and 4 forms', 'Rey Carnero: 10 técnicas y 4 formas',
        'Roi Bélier : 10 techniques et 4 formes', '羊王 ― 10の技と、4つの姿', '양왕 ― 기술 10개와 모습 4가지',
        'Rei Carneiro: 10 golpes e 4 formas', 'Король овец: 10 приёмов и 4 облика', '羊王 ― 10种招式与4种形态', '羊王 ― 10種招式與4種形態',
    ],
    'shop.boss.15.moves': [SEP[i].join(MOVES[k][i] for k in ORDER) + TAIL[i] for i in range(10)],
    # ---- 姿の名前(0 通常・1 宵闇・2 悪夢・3 金羊毛)
    'sheep.form.0': ['Normal', 'Normal', 'Normal', 'Normal', '通常', '통상', 'Normal', 'Обычный', '通常', '通常'],
    'sheep.form.1': ['Abenddämmerung', 'Dusk', 'Crepúsculo', 'Crépuscule', '宵闇', '황혼', 'Crepúsculo', 'Сумерки', '暮色', '暮色'],
    'sheep.form.2': ['Albtraum', 'Nightmare', 'Pesadilla', 'Cauchemar', '悪夢', '악몽', 'Pesadelo', 'Кошмар', '噩梦', '噩夢'],
    'sheep.form.3': ['Goldenes Vlies', 'Golden Fleece', 'Vellocino de oro', 'Toison d’or', '金羊毛', '황금 양털', 'Velo de ouro', 'Золотое руно', '金羊毛', '金羊毛'],
    'editor.sheep.forms.note': [
        'Wähle für jede Phase die Gestalt des Schafkönigs. Beim Wechsel gibt es einen Effekt, und stärkere Gestalten machen dieselben Techniken heftiger (Normal → Abenddämmerung → Albtraum → Goldenes Vlies).',
        "Choose the Sheep King's form for each phase. A cut-in plays when it changes, and stronger forms make the same moves fiercer (Normal → Dusk → Nightmare → Golden Fleece).",
        'Elige la forma del Rey Carnero para cada fase. Al cambiar aparece un efecto, y las formas más fuertes hacen más feroces las mismas técnicas (Normal → Crepúsculo → Pesadilla → Vellocino de oro).',
        "Choisissez la forme du Roi Bélier pour chaque phase. Un effet s'affiche au changement, et les formes plus fortes rendent les mêmes techniques plus féroces (Normal → Crépuscule → Cauchemar → Toison d’or).",
        '羊王は、段階ごとに姿を選べます。姿が変わる瞬間に演出が入り、強い姿ほど同じ技でも激しくなります(通常 → 宵闇 → 悪夢 → 金羊毛の順に強い)。',
        '페이즈마다 양왕의 모습을 고를 수 있어요. 모습이 바뀔 때 연출이 나오고, 강한 모습일수록 같은 기술도 더 격렬해져요(통상 → 황혼 → 악몽 → 황금 양털).',
        'Escolha a forma do Rei Carneiro para cada fase. Um efeito aparece na troca, e formas mais fortes deixam os mesmos golpes mais ferozes (Normal → Crepúsculo → Pesadelo → Velo de ouro).',
        'Выберите облик Короля овец для каждой фазы. При смене появляется эффект, а более сильный облик делает те же приёмы яростнее (Обычный → Сумерки → Кошмар → Золотое руно).',
        '可为每个阶段选择羊王的形态。切换时会有演出，形态越强，同样的招式也越猛烈（通常 → 暮色 → 噩梦 → 金羊毛）。',
        '可為每個階段選擇羊王的形態。切換時會有演出，形態越強，同樣的招式也越猛烈（通常 → 暮色 → 噩夢 → 金羊毛）。',
    ],
    'editor.sheep.interval.note': [
        'Der Schafkönig setzt jeweils nur eine Technik ein (sein Körper bewegt sich). Läuft gerade eine andere, wartet er, bis sie endet. Das Intervall ist die kürzeste Zeit, bis dieselbe Technik wieder möglich ist.',
        'The Sheep King uses one move at a time (its body moves). If another move is in progress, it waits until that ends. The interval is the shortest time before the same move can be used again.',
        'El Rey Carnero usa una técnica a la vez (su cuerpo se mueve). Si hay otra en curso, espera a que termine. El intervalo es el tiempo mínimo hasta poder repetir la misma técnica.',
        "Le Roi Bélier utilise une technique à la fois (son corps se déplace). Si une autre est en cours, il attend qu'elle se termine. L'intervalle est le délai minimal avant de pouvoir réutiliser la même technique.",
        '羊王の技は1つずつ出ます(本体が動くため)。ほかの技の途中なら、終わるまで待ちます。間隔は、同じ技を次に出せるまでの最短の時間です。',
        '양왕의 기술은 한 번에 하나씩 나와요(몸이 움직이기 때문). 다른 기술이 진행 중이면 끝날 때까지 기다려요. 간격은 같은 기술을 다시 쓸 수 있을 때까지의 최소 시간이에요.',
        'O Rei Carneiro usa um golpe por vez (o corpo se move). Se outro estiver em andamento, ele espera terminar. O intervalo é o tempo mínimo até poder usar o mesmo golpe de novo.',
        'Король овец использует приёмы по одному (его тело движется). Если идёт другой приём, он ждёт его окончания. Интервал — минимальное время до повторного использования того же приёма.',
        '羊王一次只使用一个招式（因为本体会移动）。如果其他招式正在进行，会等到结束。间隔是同一招式再次使用前的最短时间。',
        '羊王一次只使用一個招式（因為本體會移動）。如果其他招式正在進行，會等到結束。間隔是同一招式再次使用前的最短時間。',
    ],
    # ---- ホームのお知らせ(期間中だけ。押すとショップの羊王のカードへ)
    'home.season.newyear.kicker': ['Neujahr 2027', 'New Year 2027', 'Año Nuevo 2027', 'Nouvel An 2027', '2027年・未年', '2027년 양의 해', 'Ano Novo 2027', 'Новый год 2027', '2027 羊年', '2027 羊年'],
    'home.season.newyear.title': [
        'Der Schafkönig ist da!', 'The Sheep King is here!', '¡Llega el Rey Carnero!', 'Le Roi Bélier est là !', '羊王、登場！', '양왕 등장!',
        'O Rei Carneiro chegou!', 'Король овец уже здесь!', '羊王登场!', '羊王登場!',
    ],
    'home.season.newyear.body': [
        '10 Neujahrs-Techniken, 4 Gestalten. Bis 14.2.', '10 New Year moves, 4 forms. Until Feb 14', '10 técnicas de Año Nuevo, 4 formas. Hasta el 14/2',
        '10 techniques du Nouvel An, 4 formes. Jusqu’au 14/2', 'お正月の技10個と、4つの姿。2/14まで', '설날 기술 10개, 모습 4가지. 2/14까지',
        '10 golpes de Ano Novo, 4 formas. Até 14/2', '10 новогодних приёмов, 4 облика. До 14.02', '10种新年招式、4种形态。截至2/14', '10種新年招式、4種形態。截至2/14',
    ],
    # ---- ゲーム画面の知らせ
    'sheep.count': ['%d Schafe', '%d sheep', '%d ovejas', '%d moutons', '羊が%d匹', '양 %d마리', '%d carneirinhos', 'Овечек: %d', '第%d只羊', '第%d隻羊'],
    'sheep.fortune.0': ['Großes Glück', 'Great Luck', 'Gran suerte', 'Grande chance', '大吉', '대길', 'Grande sorte', 'Большая удача', '大吉', '大吉'],
    'sheep.fortune.1': ['Glück', 'Good Luck', 'Suerte', 'Chance', '吉', '길', 'Sorte', 'Удача', '吉', '吉'],
    'sheep.fortune.2': ['Pech', 'Bad Luck', 'Mala suerte', 'Malchance', '凶', '흉', 'Azar', 'Неудача', '凶', '凶'],
    'sheep.fortune.3': ['Großes Pech', 'Worst Luck', 'Pésima suerte', 'Grande malchance', '大凶', '대흉', 'Grande azar', 'Большая неудача', '大凶', '大凶'],
    'sheep.hud.dream.still': [
        'Traumzeit: steht still', 'Dream time: stopped', 'Tiempo de sueño: detenido', 'Temps du rêve : arrêté', '夢の時間: 止まっている', '꿈의 시간: 멈춤',
        'Tempo de sonho: parado', 'Время сна: стоит', '梦的时间:静止', '夢的時間:靜止',
    ],
    'sheep.hud.dream.move': [
        'Traumzeit: läuft, wenn du dich bewegst', 'Dream time: moves when you move', 'Tiempo de sueño: avanza si te mueves', 'Temps du rêve : avance si vous bougez',
        '夢の時間: 動いた分だけ進む', '꿈의 시간: 움직인 만큼 흐름', 'Tempo de sonho: anda quando você se move', 'Время сна: идёт, пока вы движетесь', '梦的时间:你动它才动', '夢的時間:你動它才動',
    ],
    'sheep.hud.day': [
        'Tag: Sonnenkugeln treffen', 'Day: sun bullets hit', 'Día: golpean las balas de sol', 'Jour : les balles soleil touchent', '昼: 日の弾が当たる', '낮: 해 탄이 맞음',
        'Dia: balas de sol acertam', 'День: бьют солнечные пули', '昼:日弹会命中', '晝:日彈會命中',
    ],
    'sheep.hud.night': [
        'Nacht: Mondkugeln treffen', 'Night: moon bullets hit', 'Noche: golpean las balas de luna', 'Nuit : les balles lune touchent', '夜: 月の弾が当たる', '밤: 달 탄이 맞음',
        'Noite: balas de lua acertam', 'Ночь: бьют лунные пули', '夜:月弹会命中', '夜:月彈會命中',
    ],
}
for k in ORDER:
    TEXT['pattern.' + k] = MOVES[k]


def mk(vals):
    assert len(vals) == len(L)
    return {'extractionState': 'manual', 'localizations': {l: {'stringUnit': {'state': 'translated', 'value': v}} for l, v in zip(L, vals)}}


d = json.loads(P.read_text(encoding='utf-8'))
S = d['strings']
for k, v in TEXT.items():
    S[k] = mk(v)
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, separators=(',', ': ')), encoding='utf-8')
print('ok', len(TEXT))
