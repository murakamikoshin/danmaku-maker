# -*- coding: utf-8 -*-
"""1.5.4(要望の対応: 逆再生・発射台の動き・弾幕バトルの相手の自機)の文言を、Localizable.xcstrings の10言語に書き込む。何度流しても同じ結果。
使い方: python3 tools/add_154_strings.py"""
import json, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / 'DanmakuApp/Localizable.xcstrings'
L = ['de', 'en', 'es', 'fr', 'ja', 'ko', 'pt-BR', 'ru', 'zh-Hans', 'zh-Hant']
TEXT = {
    # 世界のステージ一覧の並び順「おすすめ」(同じ言語の作者のステージを上に)
    'world.sort.recommended': ['Empfohlen', 'For you', 'Recomendados', 'Recommandés', 'おすすめ', '추천', 'Recomendados', 'Рекомендуем', '推荐', '推薦'],
    'editor.reverse': ['Rückwärts', 'Reverse', 'Al revés', 'À l’envers', '逆再生', '역재생', 'Ao contrário', 'Обратно', '倒放', '倒放'],
    'editor.reverse.note': [
        'Kugeln kommen vom Bildschirmrand zurück zum Emitter und verschwinden dort. (Laser, Explosionen, Minen und Boss-Spezialkugeln bleiben normal.)',
        'Bullets fly back from the screen edge into the emitter and vanish there. (Lasers, blasts, mines and boss special bullets stay normal.)',
        'Las balas vuelven desde el borde de la pantalla al emisor y desaparecen allí. (Láseres, explosiones, minas y balas especiales de jefe no cambian.)',
        'Les balles reviennent du bord de l’écran vers l’émetteur et y disparaissent. (Lasers, explosions, mines et balles spéciales de boss restent normaux.)',
        '弾が画面の端から、発射台へ向かって戻ってきて消えます(レーザー・爆発・地雷・ボス専用の弾は、そのままです)。',
        '탄이 화면 끝에서 발사기로 되돌아와 사라져요(레이저·폭발·지뢰·보스 전용 탄은 그대로예요).',
        'As balas voltam da borda da tela até o emissor e somem ali. (Lasers, explosões, minas e balas especiais de chefe não mudam.)',
        'Пули летят от края экрана обратно к излучателю и исчезают. (Лазеры, взрывы, мины и особые пули боссов не меняются.)',
        '子弹从屏幕边缘飞回发射器并消失(激光、爆炸、地雷和Boss专用子弹不变)。',
        '子彈從螢幕邊緣飛回發射器並消失(雷射、爆炸、地雷和Boss專用子彈不變)。',
    ],
    'editor.move': ['Emitter-Bewegung', 'Emitter movement', 'Movimiento del emisor', 'Mouvement de l’émetteur', '発射台の動き', '발사기 움직임', 'Movimento do emissor', 'Движение излучателя', '发射器移动', '發射器移動'],
    'editor.move.width': ['Weite', 'Range', 'Amplitud', 'Amplitude', '動く幅', '움직이는 폭', 'Amplitude', 'Размах', '移动幅度', '移動幅度'],
    'editor.move.period': ['Zeit pro Runde', 'Time per loop', 'Tiempo por vuelta', 'Durée d’un tour', '1周の秒数', '한 바퀴 시간', 'Tempo por volta', 'Время круга', '一圈秒数', '一圈秒數'],
    'editor.move.chase': ['Verfolgungstempo', 'Chase pace', 'Ritmo de persecución', 'Rythme de poursuite', '追う速さ(秒)', '쫓는 속도(초)', 'Ritmo de perseguição', 'Темп погони', '追踪速度(秒)', '追蹤速度(秒)'],
    'editor.move.note': [
        'Der Emitter bewegt sich um die gewählte Position. Feinde (Mobs) bewegen sich mit.',
        'The emitter moves around the position you set. Mobs move with it.',
        'El emisor se mueve alrededor de la posición elegida. Los enemigos se mueven con él.',
        'L’émetteur se déplace autour de la position choisie. Les ennemis bougent avec lui.',
        '決めた位置を中心に、発射台が動きます。雑魚も一緒に動きます。',
        '정한 위치를 중심으로 발사기가 움직여요. 잡몹도 함께 움직여요.',
        'O emissor se move em volta da posição escolhida. Os inimigos se movem junto.',
        'Излучатель движется вокруг заданной точки. Мобы двигаются вместе с ним.',
        '发射器以设定的位置为中心移动。杂兵也会一起移动。',
        '發射器以設定的位置為中心移動。雜兵也會一起移動。',
    ],
    'editor.move.chase.note': [
        'Bewegt sich seitlich über dein Schiff, innerhalb der Weite. Je kürzer die Zeit, desto schneller.',
        'Slides sideways toward a spot above your ship, within the range. Shorter time means faster.',
        'Se desliza de lado hacia encima de tu nave, dentro de la amplitud. Menos tiempo = más rápido.',
        'Glisse sur le côté vers le dessus de votre vaisseau, dans l’amplitude. Moins de temps = plus rapide.',
        '動く幅の中で、自機の真上へ向かって横に動きます。秒数が短いほど速く追います。',
        '움직이는 폭 안에서 내 기체 바로 위로 옆으로 움직여요. 시간이 짧을수록 빨리 쫓아와요.',
        'Desliza de lado até ficar acima da sua nave, dentro da amplitude. Menos tempo = mais rápido.',
        'Смещается вбок, к точке над вашим кораблём, в пределах размаха. Меньше время — быстрее.',
        '在移动幅度内,横向移向自机正上方。秒数越短追得越快。',
        '在移動幅度內,橫向移向自機正上方。秒數越短追得越快。',
    ],
    'move.none': ['Keine', 'None', 'Ninguno', 'Aucun', '動かない', '없음', 'Nenhum', 'Нет', '不动', '不動'],
    'move.sway': ['Links-rechts', 'Side to side', 'Lado a lado', 'Gauche-droite', '左右に往復', '좌우 왕복', 'Lado a lado', 'Влево-вправо', '左右往返', '左右往返'],
    'move.bob': ['Auf und ab', 'Up and down', 'Arriba y abajo', 'Haut-bas', '上下に往復', '상하 왕복', 'Sobe e desce', 'Вверх-вниз', '上下往返', '上下往返'],
    'move.circle': ['Kreis', 'Circle', 'Círculo', 'Cercle', '円', '원', 'Círculo', 'Круг', '圆圈', '圓圈'],
    'move.eight': ['Acht', 'Figure 8', 'Ocho', 'Huit', '8の字', '8자', 'Oito', 'Восьмёрка', '8字', '8字'],
    'move.zigzag': ['Zickzack', 'Zigzag', 'Zigzag', 'Zigzag', 'ジグザグ', '지그재그', 'Zigue-zague', 'Зигзаг', '锯齿', '鋸齒'],
    'move.chase': ['Verfolgen', 'Chase you', 'Perseguir', 'Poursuite', '自機を追う', '기체 추적', 'Perseguir', 'Преследовать', '追踪自机', '追蹤自機'],
    'shop.move.title': ['Emitter-Bewegungen', 'Emitter moves', 'Movimientos del emisor', 'Mouvements d’émetteur', '発射台の動き', '발사기 움직임', 'Movimentos do emissor', 'Движения излучателя', '发射器移动', '發射器移動'],
    'shop.move.footer': [
        'Lass deine Emitter in Formen fliegen. Links-rechts und Auf-ab sind gratis. Jeder kann Stages mit diesen Bewegungen spielen, auch ohne Kauf.',
        'Make your emitters fly in shapes. Side to side and up and down are free. Anyone can play stages that use them, even without buying.',
        'Haz que tus emisores se muevan con formas. Lado a lado y arriba-abajo son gratis. Cualquiera puede jugar niveles que los usen, aunque no los compre.',
        'Faites bouger vos émetteurs en formes. Gauche-droite et haut-bas sont gratuits. Tout le monde peut jouer aux niveaux qui les utilisent, même sans achat.',
        '発射台を、形を描いて動かせます。左右・上下の往復は無料です。使ったステージは、買っていない人も遊べます。',
        '발사기를 도형을 그리며 움직이게 할 수 있어요. 좌우·상하 왕복은 무료예요. 사용한 스테이지는 사지 않은 사람도 즐길 수 있어요.',
        'Faça seus emissores se moverem em formas. Lado a lado e sobe-desce são grátis. Qualquer um pode jogar fases que os usam, mesmo sem comprar.',
        'Заставьте излучатели двигаться по фигурам. Влево-вправо и вверх-вниз бесплатны. Уровни с ними может играть любой, даже без покупки.',
        '让发射器按图形移动。左右、上下往返免费。使用了这些移动的关卡,未购买的人也能玩。',
        '讓發射器按圖形移動。左右、上下往返免費。使用了這些移動的關卡,未購買的人也能玩。',
    ],
    'shop.move.pack': ['Bewegungspaket (alle 4)', 'Moves pack (all 4)', 'Pack de movimientos (los 4)', 'Pack mouvements (les 4)', '発射台の動き(全部入り)', '움직임 팩(4종 전부)', 'Pacote de movimentos (os 4)', 'Набор движений (все 4)', '移动全套(4种)', '移動全套(4種)'],
    'shop.move.circle': ['Fliegt einen Kreis unterhalb der Position.', 'Loops around in a circle below its spot.', 'Da vueltas en un círculo bajo su posición.', 'Tourne en cercle sous sa position.', '決めた位置から下へ、円を描いて回ります。', '정한 위치에서 아래로 원을 그리며 돌아요.', 'Gira em círculo abaixo da posição.', 'Кружит по кругу под своей точкой.', '从设定位置向下画圆旋转。', '從設定位置向下畫圓旋轉。'],
    'shop.move.eight': ['Fliegt eine liegende Acht.', 'Traces a sideways figure 8.', 'Dibuja un ocho tumbado.', 'Trace un huit couché.', '横向きの8の字を描きます。', '옆으로 누운 8자를 그려요.', 'Desenha um oito deitado.', 'Рисует лежачую восьмёрку.', '画出横向的8字。', '畫出橫向的8字。'],
    'shop.move.zigzag': ['Pendelt mit scharfen Ecken hin und her.', 'Swings left and right with sharp turns.', 'Va y viene con giros bruscos.', 'Va et vient avec des virages secs.', '角で折り返しながら、左右にカクカク動きます。', '모서리에서 꺾으며 좌우로 움직여요.', 'Vai e volta com curvas fechadas.', 'Ходит влево-вправо с резкими поворотами.', '在拐角处折返,左右急转移动。', '在拐角處折返,左右急轉移動。'],
    'shop.move.chase': ['Gleitet seitlich über dein Schiff.', 'Slides sideways to stay above your ship.', 'Se desliza para quedar sobre tu nave.', 'Glisse pour rester au-dessus de vous.', '自機の真上へ、横に追いかけてきます。', '내 기체 바로 위로 옆으로 쫓아와요.', 'Desliza para ficar acima da sua nave.', 'Скользит, держась над вашим кораблём.', '横向追到自机正上方。', '橫向追到自機正上方。'],
    'settings.battleghost': ['Gegner im Duell zeigen', 'Show rival in battles', 'Ver al rival en batallas', 'Voir l’adversaire en duel', 'バトルで相手の自機を出す', '배틀에서 상대 기체 표시', 'Mostrar rival nas batalhas', 'Показывать соперника в битве', '对战时显示对手自机', '對戰時顯示對手自機'],
    'settings.battleghost.note': [
        'Zeigt das Schiff des Gegners im Danmaku-Duell blass an. Ausgeschaltet siehst du nur die Explosion, wenn er getroffen wird.',
        'Shows your rival’s ship faintly in Danmaku Battle. When off, you only see the blast when they go down.',
        'Muestra tenue la nave del rival en la Batalla Danmaku. Si lo apagas, solo verás la explosión cuando caiga.',
        'Affiche faiblement le vaisseau adverse dans le Duel Danmaku. Désactivé, vous ne voyez que l’explosion quand il tombe.',
        '弾幕バトルで、相手の自機を薄く出します。オフにすると、相手が落ちたときの爆発だけが出ます。',
        '탄막 배틀에서 상대 기체를 흐리게 보여줘요. 끄면 상대가 격추될 때의 폭발만 나와요.',
        'Mostra a nave do rival de leve na Batalha Danmaku. Desligado, você só vê a explosão quando ele cai.',
        'Показывает корабль соперника полупрозрачным в Данмаку-битве. Если выключить, видно только взрыв, когда он падает.',
        '在弹幕对战中淡淡显示对手的自机。关闭后,只在对手被击落时显示爆炸。',
        '在彈幕對戰中淡淡顯示對手的自機。關閉後,只在對手被擊落時顯示爆炸。',
    ],
}
# ショップのタブ「パターン」に、発射台の動きも入った。短く書ける言語だけ名前を変える(ほかは今の名前で中身を表せている)
TAB = {'ja': '弾幕・動き', 'ko': '탄막·이동', 'zh-Hans': '弹幕·移动', 'zh-Hant': '彈幕·移動'}
d = json.loads(P.read_text(encoding='utf-8'))
for key, vals in TEXT.items():
    assert len(vals) == len(L), key
    d['strings'][key] = {'extractionState': 'manual', 'localizations': {l: {'stringUnit': {'state': 'translated', 'value': v}} for l, v in zip(L, vals)}}
for l, v in TAB.items():
    d['strings']['shop.tab.patterns']['localizations'][l]['stringUnit']['value'] = v
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, separators=(',', ': ')), encoding='utf-8')
print(len(TEXT), '件')
