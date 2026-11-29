# -*- coding: utf-8 -*-
"""1.5.1(要望の対応)の文言を、Localizable.xcstrings の10言語に書き込む。何度流しても同じ結果。
使い方: python3 tools/add_151_strings.py
並びは L と同じ(de, en, es, fr, ja, ko, pt-BR, ru, zh-Hans, zh-Hant)"""
import json, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / 'DanmakuApp/Localizable.xcstrings'
L = ['de', 'en', 'es', 'fr', 'ja', 'ko', 'pt-BR', 'ru', 'zh-Hans', 'zh-Hant']

TEXT = {
    # ---- 設定: 自機のまわりの演出・自機の弾を薄く
    'settings.shipfx': [
        'Effekte ums Schiff', 'Effects around your ship', 'Efectos alrededor de la nave', 'Effets autour du vaisseau', '自機のまわりの演出',
        '기체 주변 연출', 'Efeitos ao redor da nave', 'Эффекты вокруг корабля', '自机周围的特效', '自機周圍的特效',
    ],
    'settings.shipfx.note': [
        'Aura, Spur und Trefferfunken um dein Schiff. Ausschalten macht gegnerische Kugeln besser sichtbar.',
        'The aura, trail and hit sparks around your ship. Turn off to see enemy bullets more clearly.',
        'El aura, la estela y las chispas alrededor de tu nave. Desactívalo para ver mejor las balas enemigas.',
        'L’aura, la traînée et les étincelles autour du vaisseau. Désactivez pour mieux voir les balles ennemies.',
        '自機のまわりに出るオーラ・軌跡・被弾の光です。オフにすると、敵の弾が見やすくなります。',
        '기체 주변의 오라·궤적·피격 빛이에요. 끄면 적의 탄이 더 잘 보여요.',
        'A aura, o rastro e as faíscas ao redor da nave. Desative para ver melhor as balas inimigas.',
        'Аура, след и искры вокруг корабля. Отключите, чтобы лучше видеть вражеские пули.',
        '自机周围的光环、轨迹和受击闪光。关闭后更容易看清敌方子弹。',
        '自機周圍的光環、軌跡和受擊閃光。關閉後更容易看清敵方子彈。',
    ],
    'settings.dimshots': [
        'Eigene Schüsse blasser', 'Fainter player shots', 'Disparos propios más tenues', 'Tirs du joueur plus pâles', '自機の弾を薄く表示',
        '내 탄을 흐리게 표시', 'Tiros da nave mais fracos', 'Свои выстрелы бледнее', '自机子弹半透明', '自機子彈半透明',
    ],
    'settings.dimshots.note': [
        'Zeigt deine Schüsse halbtransparent, damit gegnerische Kugeln beim Angriff auf den Boss gut sichtbar bleiben.',
        'Draws your shots semi-transparent so enemy bullets stay easy to see while you attack the boss.',
        'Muestra tus disparos semitransparentes para ver bien las balas enemigas mientras atacas al jefe.',
        'Affiche vos tirs en semi-transparence pour bien voir les balles ennemies pendant que vous attaquez le boss.',
        'ボスを撃っている間も敵の弾が見やすいように、自機の弾を半透明で描きます。',
        '보스를 공격하는 동안에도 적의 탄이 잘 보이도록, 내 탄을 반투명으로 그려요.',
        'Mostra seus tiros semitransparentes para ver bem as balas inimigas enquanto ataca o chefe.',
        'Рисует ваши выстрелы полупрозрачными, чтобы вражеские пули были видны во время атаки на босса.',
        '将自机子弹画成半透明,攻击Boss时也能看清敌方子弹。',
        '將自機子彈畫成半透明,攻擊Boss時也能看清敵方子彈。',
    ],
    # ---- マイステージのフォルダ
    'mystage.folder.all': ['Alle', 'All', 'Todas', 'Toutes', 'すべて', '전체', 'Todas', 'Все', '全部', '全部'],
    'mystage.folder.new': ['Neuer Ordner', 'New folder', 'Nueva carpeta', 'Nouveau dossier', '新しいフォルダ', '새 폴더', 'Nova pasta', 'Новая папка', '新建文件夹', '新增資料夾'],
    'mystage.folder.add': ['Ordner', 'Folder', 'Carpeta', 'Dossier', 'フォルダへ', '폴더로', 'Pasta', 'В папку', '放入文件夹', '放入資料夾'],
    'mystage.folder.move': ['In welchen Ordner?', 'Move to which folder?', '¿A qué carpeta?', 'Dans quel dossier ?', 'どのフォルダに入れますか?', '어느 폴더에 넣을까요?', 'Para qual pasta?', 'В какую папку?', '放入哪个文件夹?', '放入哪個資料夾?'],
    'mystage.folder.out': ['Aus dem Ordner nehmen', 'Remove from folder', 'Sacar de la carpeta', 'Retirer du dossier', 'フォルダから出す', '폴더에서 빼기', 'Tirar da pasta', 'Убрать из папки', '移出文件夹', '移出資料夾'],
    'mystage.folder.menu': ['Ordner', 'Folder', 'Carpeta', 'Dossier', 'フォルダ', '폴더', 'Pasta', 'Папка', '文件夹', '資料夾'],
    'mystage.folder.rename': ['Umbenennen', 'Rename', 'Cambiar nombre', 'Renommer', '名前を変える', '이름 바꾸기', 'Renomear', 'Переименовать', '重命名', '重新命名'],
    'mystage.folder.delete': ['Ordner löschen', 'Delete folder', 'Eliminar carpeta', 'Supprimer le dossier', 'フォルダを消す', '폴더 삭제', 'Excluir pasta', 'Удалить папку', '删除文件夹', '刪除資料夾'],
    'mystage.folder.delete.note': [
        'Beim Löschen des Ordners bleiben die Stages erhalten.', 'Deleting a folder keeps the stages inside it.',
        'Al eliminar la carpeta, las fases se conservan.', 'Supprimer le dossier conserve les niveaux qu’il contient.',
        'フォルダを消しても、中のステージは消えません。', '폴더를 삭제해도 안의 스테이지는 지워지지 않아요.',
        'Excluir a pasta mantém as fases dentro dela.', 'При удалении папки уровни в ней сохраняются.',
        '删除文件夹不会删除其中的关卡。', '刪除資料夾不會刪除其中的關卡。',
    ],
    'mystage.folder.placeholder': ['Ordnername (bis 16 Zeichen)', 'Folder name (up to 16 characters)', 'Nombre (hasta 16 caracteres)', 'Nom (16 caractères max.)', 'フォルダの名前(16文字まで)', '폴더 이름(16자까지)', 'Nome (até 16 caracteres)', 'Название (до 16 символов)', '文件夹名称(最多16个字)', '資料夾名稱(最多16個字)'],
    # ---- エディタ: 弾の大きさ・発射位置のずれ・画面の外でも消さない・段階ごとの動き
    'editor.size': ['Kugelgröße', 'Bullet size', 'Tamaño de bala', 'Taille des balles', '弾の大きさ', '탄 크기', 'Tamanho da bala', 'Размер пуль', '子弹大小', '子彈大小'],
    'editor.jitter': ['Startpunkt streuen', 'Scatter origin', 'Dispersar origen', 'Disperser l’origine', '発射位置をずらす', '발사 위치 흩뜨리기', 'Espalhar origem', 'Разброс точки', '发射位置偏移', '發射位置偏移'],
    'editor.jitter.off': ['Aus', 'Off', 'No', 'Non', 'なし', '없음', 'Não', 'Нет', '无', '無'],
    'editor.offscreen': ['Außerhalb nicht löschen', 'Keep off-screen bullets', 'Mantener fuera de pantalla', 'Garder hors écran', '画面の外でも消さない', '화면 밖에서도 지우지 않기', 'Manter fora da tela', 'Не удалять за экраном', '出屏不消失', '出畫面不消失'],
    'editor.offscreen.note': [
        'Kugeln, die den Bildschirm verlassen, bleiben eine Weile bestehen und können zurückkommen (z. B. gekrümmte Bahnen).',
        'Bullets that leave the screen stay for a while, so curving bullets can come back.',
        'Las balas que salen de la pantalla se mantienen un tiempo, así las curvas pueden volver.',
        'Les balles qui sortent de l’écran restent un moment, pour que les trajectoires courbes puissent revenir.',
        '画面の外へ出た弾を、しばらく消さずに残します。曲がる弾が戻ってこられます。',
        '화면 밖으로 나간 탄을 잠시 지우지 않고 남겨요. 휘는 탄이 다시 돌아올 수 있어요.',
        'As balas que saem da tela ficam por um tempo, então as curvas podem voltar.',
        'Пули, вылетевшие за экран, остаются какое-то время, и изогнутые траектории могут вернуться.',
        '飞出屏幕的子弹会暂时保留,弯曲的子弹可以飞回来。',
        '飛出畫面的子彈會暫時保留,彎曲的子彈可以飛回來。',
    ],
    'editor.phases.move': ['Bewegung je Phase', 'Movement per phase', 'Movimiento por fase', 'Mouvement par phase', '段階ごとの動き', '단계별 움직임', 'Movimento por fase', 'Движение по фазам', '各阶段的移动', '各階段的移動'],
    'editor.phases.move.note': [
        'Phase 1 nutzt die oben gewählte Bewegung. Beim Phasenwechsel gleitet der Boss sanft in die neue Bewegung.',
        'Phase 1 uses the movement chosen above. When the phase changes, the boss glides smoothly into the new movement.',
        'La fase 1 usa el movimiento elegido arriba. Al cambiar de fase, el jefe pasa suavemente al nuevo movimiento.',
        'La phase 1 utilise le mouvement choisi plus haut. Au changement de phase, le boss glisse en douceur vers le nouveau mouvement.',
        '第1段階は、上で選んだボスの動きです。段階が変わると、ボスは新しい動きへなめらかに移ります。',
        '1단계는 위에서 고른 보스 움직임이에요. 단계가 바뀌면 보스가 새 움직임으로 부드럽게 옮겨 가요.',
        'A fase 1 usa o movimento escolhido acima. Ao mudar de fase, o chefe passa suavemente para o novo movimento.',
        'В фазе 1 используется движение, выбранное выше. При смене фазы босс плавно переходит к новому движению.',
        '第1阶段使用上面选择的Boss移动方式。阶段切换时,Boss会平滑地过渡到新的移动方式。',
        '第1階段使用上面選擇的Boss移動方式。階段切換時,Boss會平滑地過渡到新的移動方式。',
    ],
    'editor.phases.move.reversed': ['%@ (rückwärts)', '%@ (reversed)', '%@ (inverso)', '%@ (inversé)', '%@(逆向き)', '%@(역방향)', '%@ (invertido)', '%@ (обратно)', '%@(反向)', '%@(反向)'],

}


def mk(vals):
    assert len(vals) == len(L)
    return {'extractionState': 'manual', 'localizations': {l: {'stringUnit': {'state': 'translated', 'value': v}} for l, v in zip(L, vals)}}


d = json.loads(P.read_text(encoding='utf-8'))
S = d['strings']
for k, v in TEXT.items():
    S[k] = mk(v)
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, separators=(',', ': ')), encoding='utf-8')
print('ok')
