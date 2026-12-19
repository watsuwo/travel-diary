"""日本語のストア画像を作成。python3 make_store_screenshots.py <catalogの撮影先> [出力先]

素材は app/integration_test/catalog/README.md の iPhone 18 Pro で撮影。
Chrome はアイコンの生成と共通。別の場所にある場合は CHROME で指定する。
"""
import argparse
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from PIL import Image

HERE = Path(__file__).resolve().parent
FONT = HERE.parents[1] / 'assets/fonts/NotoSansJP-VariableFont_wght.ttf'
ART = HERE.parents[2] / 'firebase/hosting/assets/coast.svg'
CHROME = os.environ.get('CHROME', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome')
SIZE = (1320, 2868)
# 保存名、画面ID、見出し、補足、背景
PAGES = [
    ('01_about', 'H01', '次の休み、<br>どこ行こう？', 'カップルの予定・写真共有アプリ', 'coast'),
    ('02_places', 'P01', '行きたい場所を<br>ふたりで持ち寄る', 'SNSの「共有」からリストに保存。', 'cream'),
    ('03_calendar', 'C01', '次のデートも、<br>ふたりの記念日も', '同じカレンダーで予定を確認。', 'blush'),
    ('04_free_days', 'P16', 'ふたりとも<br>空いている日は？', '予定のある日を除いて、候補を表示。', 'mint'),
    ('05_weekend', 'W01', '次の行き先に<br>迷ったら', '近くのイベントを開催月で探せる。', 'cream'),
    ('06_photos', 'M26', 'その日の写真が<br>すぐ見つかる', 'ふたりで見たい写真だけを共有。', 'blush'),
    ('07_stamp', 'M11', 'ふたりの写真を<br>同じ思い出に', '行き先と日付を添えて残せます。', 'mint'),
    ('08_record', 'R01', '行ったところが<br>地図に増えていく', '都道府県と1年のおでかけを振り返る。', 'cream'),
]


def layout(source, title, caption, theme, screen):
    return f"""<!doctype html><html lang="ja"><meta charset="utf-8">
<style>
@font-face {{font-family:Noto;src:url("{FONT.as_uri()}");font-weight:100 900}}
* {{box-sizing:border-box;margin:0}}
body {{font-family:Noto,sans-serif;text-align:center;color:#173e48;overflow:hidden}}
.cream {{background:#fff5e6;--dot:#ffbbbd;--line:#9de0ce}}
.blush {{background:#ffedee;--dot:#9de0ce;--line:#ffafbb}}
.mint,.coast {{background:#d6f5ee;--dot:#ffbbbd;--line:#ffa9a9}}
h1 {{margin-top:90px;font-size:119px;font-weight:850;line-height:1.26;letter-spacing:.015em}}
h1:after {{content:"";display:block;margin:16px auto 38px;width:590px;
height:16px;background:var(--line);border-radius:50%;transform:rotate(-2deg)}}
p {{font-size:51px;font-weight:600;line-height:1.45}}
.phone {{position:absolute;top:635px;left:50%;transform:translateX(-50%);width:1110px;
background:#173e48;border:20px solid #173e48;border-radius:126px;
box-shadow:22px 38px #173e481c;overflow:hidden}}
/* カタログのステータス領域とホームインジケータの余白だけを除く */
.phone img {{width:100%;display:block;margin:-14.93% 0 -8.79%}}
body:before,body:after {{content:"";position:absolute;z-index:-1;border-radius:50%}}
body:before {{width:1000px;height:1000px;right:-455px;top:796px;background:var(--dot)}}
body:after {{width:790px;height:790px;left:-345px;bottom:62px;background:var(--line)}}
.blush:before {{left:-455px}}
.blush:after {{left:auto;right:-345px}}
.ticks {{position:absolute;width:133px;left:29px;top:538px}}
.coast {{background:#fcf9f4}}
.coast header {{background:#d6f5ee url("{ART.as_uri()}") no-repeat center bottom;
background-size:100% auto;height:1190px;position:relative}}
.coast h1 {{position:relative;margin:0;padding-top:117px;font-size:120px;line-height:1.19}}
.coast h1:after {{margin-top:9px}}
.coast p {{position:absolute;top:42px;width:100%;font-size:47px}}
.coast .phone {{width:905px;top:1090px}}
.coast .ticks,.coast:before,.coast:after {{display:none}}
/* 空き日の一覧は下の空白を省き、日付を大きく見せる。 */
.P16 .phone {{width:1210px;top:669px;height:1510px}}
.P16 .ticks {{left:8px}}
.pair {{display:none}}
.P16 .pair {{display:block;position:absolute;top:2315px;width:490px;left:415px}}
</style><body class="{theme} {screen}">
<header><h1>{title}</h1><p>{caption}</p></header>
<svg class="ticks" viewBox="0 0 55 62"><path d="M12 16l16 17M3 45l19 5M41 5l2 19"
stroke="#ea7984" stroke-width="5" stroke-linecap="round"/></svg>
<div class="phone"><img src="{source.as_uri()}"></div>
<svg class="pair" viewBox="210 160 302 215">
<use href="{ART.as_uri()}#friend" x="280" y="260" color="#9de0ce"/>
<use href="{ART.as_uri()}#friend" x="422" y="267" color="#f6aec5"/>
</svg></body></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('shots', type=Path)
    parser.add_argument('output', nargs='?', type=Path, default=HERE/'screenshots/ja')
    args = parser.parse_args()
    for asset in (ART, FONT):
        if not asset.is_file():
            raise FileNotFoundError(asset)
    with TemporaryDirectory() as tmp:
        work = Path(tmp)
        page = work / 'store.html'
        for name, screen, title, caption, theme in PAGES:
            source = (args.shots / f'{screen}.png').resolve()
            with Image.open(source) as image:
                if image.size != (1206, 2622):
                    raise ValueError(f'{source}: 1206×2622 の素材が必要です')
            page.write_text(layout(source, title, caption, theme, screen), encoding='utf-8')
            target = work / f'{name}.png'
            subprocess.run([
                CHROME, '--headless=new', '--no-first-run', '--disable-gpu',
                '--disable-background-networking', '--allow-file-access-from-files', '--hide-scrollbars',
                f'--user-data-dir={work}/profile', '--force-device-scale-factor=1',
                '--window-size=1320,2868', '--virtual-time-budget=1500',
                f'--screenshot={target}', page.as_uri(),
            ], check=True, timeout=45)
            with Image.open(target) as image:
                if image.size != SIZE or image.mode != 'RGB':
                    raise ValueError(f'{target}: {image.size}, {image.mode}')
        args.output.mkdir(parents=True, exist_ok=True)
        for target in work.glob('*.png'):
            (args.output / target.name).write_bytes(target.read_bytes())


if __name__ == '__main__':
    main()
