# -*- coding: utf-8 -*-
"""1.5.6(キャラクターのボスの「動かない」が、その場でゆれていた不具合の修正)の文言を、Localizable.xcstrings の10言語に書き込む。何度流しても同じ結果。
使い方: python3 tools/add_156_strings.py"""
import json, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / 'DanmakuApp/Localizable.xcstrings'
L = ['de', 'en', 'es', 'fr', 'ja', 'ko', 'pt-BR', 'ru', 'zh-Hans', 'zh-Hant']
TEXT = {
    # キャラクターのボスの、その場でゆれる動き(これまでの「動かない」=0 の動き。「動かない」は 11 になった)
    'editor.boss.move.sway': ['Schweben', 'Hover', 'Flotar', 'Flotter', 'ゆらゆら', '흔들흔들', 'Flutuar', 'Парить', '摇摆', '搖擺'],
    # 投稿で解放した見た目の「ごほうびが届きました」(%@ はテーマの名前: 金色・ネオン・虹)
    'reward.notice.look': ['Look „%@“ (fürs Posten)', 'Look “%@” (for posting)', 'Estilo «%@» (por publicar)', 'Style « %@ » (publication)', '投稿のごほうび 見た目「%@」', '투고 보상 외형 「%@」', 'Visual “%@” (por publicar)', 'Облик «%@» (за публикации)', '投稿奖励 外观「%@」', '投稿獎勵 外觀「%@」'],
}
d = json.loads(P.read_text(encoding='utf-8'))
for key, vals in TEXT.items():
    assert len(vals) == len(L), key
    d['strings'][key] = {'extractionState': 'manual', 'localizations': {l: {'stringUnit': {'state': 'translated', 'value': v}} for l, v in zip(L, vals)}}
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, separators=(',', ': ')), encoding='utf-8')
print(len(TEXT), '件')
