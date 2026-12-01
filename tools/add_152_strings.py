# -*- coding: utf-8 -*-
"""1.5.2(要望の対応)の文言を、Localizable.xcstrings の10言語に書き込む。何度流しても同じ結果。
使い方: python3 tools/add_152_strings.py"""
import json, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / 'DanmakuApp/Localizable.xcstrings'
L = ['de', 'en', 'es', 'fr', 'ja', 'ko', 'pt-BR', 'ru', 'zh-Hans', 'zh-Hant']
TEXT = {
    'a11y.type': ['Tippen, um eine Zahl einzugeben', 'Tap to type a number', 'Toca para escribir un número', 'Touchez pour saisir un nombre', '押すと、数字を入力できます', '누르면 숫자를 입력할 수 있어요', 'Toque para digitar um número', 'Нажмите, чтобы ввести число', '点按可输入数字', '點按可輸入數字'],
    'editor.emitters.list': ['Emitterliste', 'Emitter list', 'Lista de emisores', 'Liste des émetteurs', '発射台の一覧', '발사기 목록', 'Lista de emissores', 'Список излучателей', '发射器列表', '發射器列表'],
    'editor.emitters.foldall': ['Alle einklappen', 'Fold all', 'Plegar todo', 'Tout replier', 'ぜんぶ畳む', '모두 접기', 'Recolher tudo', 'Свернуть все', '全部收起', '全部收起'],
    'editor.emitters.openall': ['Alle ausklappen', 'Open all', 'Abrir todo', 'Tout déplier', 'ぜんぶ開く', '모두 펼치기', 'Abrir tudo', 'Развернуть все', '全部展开', '全部展開'],
    'editor.emitter.memo': ['Name (für dich, bis 12 Zeichen)', 'Name (just for you, up to 12)', 'Nombre (solo para ti, hasta 12)', 'Nom (pour vous, 12 max.)', '名前(自分用のメモ。12文字まで)', '이름(나만 보는 메모, 12자까지)', 'Nome (só para você, até 12)', 'Имя (для себя, до 12)', '名称(自用备注,最多12字)', '名稱(自用備註,最多12字)'],
    'editor.beam.charge': ['Vorwarnung', 'Warning time', 'Tiempo de aviso', 'Durée d’alerte', '予告の長さ', '예고 시간', 'Tempo de aviso', 'Предупреждение', '预警时间', '預警時間'],
    'editor.beam.fire': ['Strahldauer', 'Firing time', 'Duración del rayo', 'Durée du tir', '照射の長さ', '발사 시간', 'Duração do raio', 'Длительность луча', '照射时间', '照射時間'],
    'editor.beam.fire.auto': ['Standard', 'Default', 'Normal', 'Standard', '標準', '기본', 'Padrão', 'Обычная', '标准', '標準'],
    'editor.beam.note': [
        'Zeit von der Warnlinie bis zum Schuss und wie lange der Laser bleibt.', 'How long the warning line shows before the laser fires, and how long the laser stays.',
        'Tiempo desde la línea de aviso hasta el disparo y cuánto dura el láser.', 'Durée entre la ligne d’alerte et le tir, puis durée du laser.',
        'レーザーの予告線が出てから撃つまでの時間と、撃っている時間です。', '레이저 예고선이 나온 뒤 발사까지의 시간과 발사하는 시간이에요.',
        'Tempo da linha de aviso até o disparo e quanto o laser dura.', 'Время от линии предупреждения до выстрела и длительность лазера.',
        '激光从预警线出现到发射的时间,以及照射的时间。', '雷射從預警線出現到發射的時間,以及照射的時間。',
    ],
    'play.hold': ['Ausharren %lld s', 'Endure %lld s', 'Resiste %lld s', 'Tenez %lld s', '耐久 あと%lld秒', '버티기 %lld초', 'Resista %lld s', 'Держитесь %lld с', '坚持 %lld秒', '堅持 %lld秒'],
    'editor.phases.hold': ['Ausharr-Phasen', 'Endurance phases', 'Fases de resistencia', 'Phases d’endurance', '耐久の段階', '버티기 단계', 'Fases de resistência', 'Фазы на выживание', '坚持阶段', '堅持階段'],
    'editor.phases.hold.off': ['Aus', 'Off', 'No', 'Non', 'なし', '없음', 'Não', 'Нет', '无', '無'],
    'editor.phases.hold.note': [
        'In einer Ausharr-Phase ist der Boss unverwundbar. Nach der eingestellten Zeit beginnt die nächste Phase (in der letzten Phase ist der Boss besiegt).',
        'During an endurance phase the boss takes no damage. Survive the set time to reach the next phase (in the last phase, the boss is defeated).',
        'En una fase de resistencia el jefe no recibe daño. Sobrevive el tiempo indicado para pasar a la siguiente (en la última, el jefe cae).',
        'Pendant une phase d’endurance, le boss ne subit aucun dégât. Survivez le temps indiqué pour passer à la suite (à la dernière phase, le boss est vaincu).',
        '耐久の段階では、ボスに攻撃が効きません。決めた秒数を耐えると、次の段階へ進みます(最後の段階なら、ボスを倒したことになります)。',
        '버티기 단계에서는 보스에게 공격이 통하지 않아요. 정한 시간을 버티면 다음 단계로 넘어가요(마지막 단계라면 보스를 쓰러뜨린 것이 돼요).',
        'Numa fase de resistência o chefe não sofre dano. Sobreviva o tempo definido para avançar (na última fase, o chefe é derrotado).',
        'В фазе на выживание босс неуязвим. Продержитесь заданное время, чтобы перейти дальше (в последней фазе босс будет побеждён).',
        '坚持阶段中Boss不会受到伤害。坚持到设定的秒数后进入下一阶段(若是最后阶段,则视为击败Boss)。',
        '堅持階段中Boss不會受到傷害。堅持到設定的秒數後進入下一階段(若是最後階段,則視為擊敗Boss)。',
    ],
    'editor.phases.hold.toolong': [
        'Die Ausharr-Zeiten erreichen das Zeitlimit. So ist die Stage nicht schaffbar.', 'Endurance time reaches the time limit, so this can’t be cleared.',
        'El tiempo de resistencia alcanza el límite, así que no se puede superar.', 'Le temps d’endurance atteint la limite : impossible de terminer.',
        '耐久の合計が制限時間に届いています。このままではクリアできません。', '버티기 시간의 합계가 제한 시간에 닿아요. 이대로는 클리어할 수 없어요.',
        'O tempo de resistência atinge o limite, então não dá para concluir.', 'Время выживания достигает лимита: пройти невозможно.',
        '坚持时间合计已达到限制时间,无法通关。', '堅持時間合計已達到限制時間,無法通關。',
    ],
    'shop.custom.colors': ['Bild je Kugelfarbe', 'Image per bullet color', 'Imagen por color de bala', 'Image par couleur de balle', '弾の色ごとに画像を選ぶ', '탄 색깔별로 이미지 선택', 'Imagem por cor de bala', 'Картинка для каждого цвета пуль', '按子弹颜色选择图片', '按子彈顏色選擇圖片'],
    'shop.custom.colors.note': [
        'Je Kugelfarbe ein eigenes Bild. Farben ohne Bild nutzen das Kugelbild oben.', 'Use a different image for each bullet color. Colors without one use the bullet image above.',
        'Usa una imagen distinta por color. Los colores sin imagen usan la de arriba.', 'Une image par couleur. Les couleurs sans image utilisent celle du dessus.',
        '発射台の「弾の色」ごとに、ちがう画像を使えます。選んでいない色は、上の「弾」の画像になります。', '발사기의 탄 색깔마다 다른 이미지를 쓸 수 있어요. 고르지 않은 색은 위의 탄 이미지가 돼요.',
        'Use uma imagem diferente por cor. Cores sem imagem usam a de cima.', 'Своя картинка для каждого цвета. Цвета без картинки используют картинку выше.',
        '每种子弹颜色可使用不同图片。未选择的颜色使用上方的子弹图片。', '每種子彈顏色可使用不同圖片。未選擇的顏色使用上方的子彈圖片。',
    ],
    'shop.custom.empty.color': ['Kein eigenes Bild', 'No image of its own', 'Sin imagen propia', 'Pas d’image propre', 'この色だけの画像はありません', '이 색 전용 이미지 없음', 'Sem imagem própria', 'Нет своей картинки', '未设置该颜色的图片', '未設定該顏色的圖片'],
    'shop.custom.size': ['Größe (nur Optik)', 'Size (look only)', 'Tamaño (solo visual)', 'Taille (visuel)', '大きさ(見た目だけ)', '크기(겉모습만)', 'Tamanho (só visual)', 'Размер (вид)', '大小(仅外观)', '大小(僅外觀)'],
}
d = json.loads(P.read_text(encoding='utf-8'))
for key, vals in TEXT.items():
    assert len(vals) == len(L), key
    d['strings'][key] = {'extractionState': 'manual', 'localizations': {l: {'stringUnit': {'state': 'translated', 'value': v}} for l, v in zip(L, vals)}}
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, separators=(',', ': ')), encoding='utf-8')
print(len(TEXT), '件')
