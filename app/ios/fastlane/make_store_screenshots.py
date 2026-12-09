# App Store のスクリーンショット (ja) を作る。1320x2868 (6.9 インチ)。
# 使い方: python3 make_store_screenshots.py <画面の写真のフォルダ> [出力先]
# 画面の写真は、見本のデータで撮った画面一覧 (app/integration_test/catalog/。撮り方はそこの README.md) の <画面ID>.png。
# 見出しの文・使う画面・切符を置く高さ・順番は、下の items を直して作り直す。
#
# 見た目 (docs/DESIGN.md の「言葉」のストアのスクリーンショット。2026-12-09、色は 2026-12-10):
# - アプリの画面を 1 枚まるごと全面に敷き、その上に横向きの切符を少し傾けて置く。見出しは切符に書く。
#   似たアプリのスクリーンショットは「上に見出し、下に端末の枠ごとの画面」ばかりなので、その分け方をしない。
#   切符は画面の空いているところ (たいてい下のほう) に、手で置いたように傾けて重ねる。
# - 見出しは「何ができるか」をそのまま短く言う。画面の中の店の名前や日付、札の言葉 (貯める・決める) は使わない
#   (具体的すぎたり言葉が短すぎたりして、意味が伝わらなかった)。「ふたりの〜」「ひと目で」「振り返る」で飾らない。
# - 切符は深い青緑の地に白い文字 (明るい画面の上で、縮小しても浮くように)。アプリの見出しの面と同じ色。
#   右の欄は細い線で区切る (アプリの切符と同じ。地紋・ミシン目・鋏の切り込みは付けない)。
#   ピンクは日付印だけ (1 枚目の切符と、日付印の画面)、ミントは 1 枚目の手順の番号だけ。どちらもアイコンのふたりと同じ色。
import glob, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1].rstrip('/') + '/'
OUT = (sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, 'screenshots', 'ja')).rstrip('/') + '/'
FONTS = os.path.join(HERE, '..', '..', 'assets', 'fonts')
ICON = os.path.join(HERE, '..', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', 'Icon-App-1024x1024@1x.png')
os.makedirs(OUT, exist_ok=True)

W, H = 1320, 2868
PETROL = (0x17, 0x3E, 0x48)    # 深い青緑 (AppTheme.petrol。アプリの見出しの面)
MINT = (0x9D, 0xE0, 0xCE)      # ミント (AppTheme.mint)
PINK = (0xF6, 0xAE, 0xC5)      # ピンク (AppTheme.pink)
FACE = (0xFF, 0xFF, 0xFF)      # 切符の上の文字
TICKET = PETROL                # スクリーンショットの切符は深い青緑 (明るい画面の上で浮くように)
SOFT = (0xC9, 0xDD, 0xD7)      # 青緑の上の補足の文字
RULE = (0x3E, 0x63, 0x6B)      # 青緑の上の区切りの線

def noto(size, weight):
    f = ImageFont.truetype(os.path.join(FONTS, 'NotoSansJP-VariableFont_wght.ttf'), size)
    f.set_variation_by_axes([weight])
    return f

def barlow(size):
    return ImageFont.truetype(os.path.join(FONTS, 'BarlowCondensed-SemiBold.ttf'), size)

head_font = noto(92, 800)
sub_font = noto(40, 500)
stub_no = barlow(96)
stub_small = noto(26, 700)
stamp_text = noto(28, 700)
stamp_num = barlow(42)

# (ファイル名, 画面, 見出し, 補足, 切符の上の端の高さ, 傾き (度))
items = [
    ('01_about', 'H01', None, None, 1420, -3),
    ('02_places', 'P01', '行きたいお店を\nふたりでメモ', '相手が保存したお店も、同じリストに入ります', 1760, 3),
    ('03_save', 'P36', 'SNSで見つけたら\nそのまま保存', 'ほかのアプリの「共有」ボタンから入ります', 1800, -3),
    ('04_free_days', 'P16', '空いている日が\nすぐわかる', 'ふたりの予定を見て、行ける日を出します', 1700, 3),
    ('05_stamp', 'M11', '行った日の写真を\n日付つきで残す', '残したい写真だけを選べます', 1800, 3),
    ('06_calendar', 'C01', '予定と記念日を\nふたりで共有', '付き合って何日目かも数えます', 1990, -3),
    ('07_map', 'M08', '行った場所が\n地図にたまる', '1年前の同じ日には、お知らせが届きます', 1870, 3),
    ('08_privacy', 'S12', '写真は暗号化\n運営にも見えない', 'ペアの解除も、ひとりでできます', 2060, -3),
]

def clean(shot):
    # 開発用の版で撮った写真の右上の「DEBUG」の帯を、その下の地の色で消す
    d = ImageDraw.Draw(shot)
    d.rectangle((shot.width - 260, 0, shot.width, 175), fill=shot.getpixel((shot.width - 280, 20)))
    return shot

def stamp_layer(r, top, bottom, angle):
    # ピンクの日付印 (アプリの印と同じ二重の丸)
    size = r * 2 + 8
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    o, col = 4, PINK + (245,)
    d.ellipse((o, o, o + r * 2, o + r * 2), outline=col, width=6)
    d.ellipse((o + 15, o + 15, o + r * 2 - 15, o + r * 2 - 15), outline=col, width=2)
    w1 = d.textlength(top, font=stamp_text)
    w2 = d.textlength(bottom, font=stamp_num)
    d.text((o + r - w1 / 2, o + r - 50), top, font=stamp_text, fill=col)
    d.text((o + r - w2 / 2, o + r - 6), bottom, font=stamp_num, fill=col)
    return layer.rotate(angle, resample=Image.BICUBIC, expand=True)

def ticket(width, height, no, draw_body, stamp=None):
    # 横向きの切符。細い線で区切った右の欄に通し番号
    t = Image.new('RGBA', (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    d.rounded_rectangle((0, 0, width - 1, height - 1), radius=28, fill=TICKET + (255,))
    stub = 230
    px = width - stub
    d.line((px, 40, px, height - 40), fill=RULE + (255,), width=3)
    n = f'{no:02d}'
    d.text((px + (stub - d.textlength(n, font=stub_no)) / 2, height / 2 - 92), n, font=stub_no, fill=FACE + (255,))
    s = 'お出かけ手帳'
    d.text((px + (stub - d.textlength(s, font=stub_small)) / 2, height / 2 + 30), s, font=stub_small, fill=SOFT + (255,))
    draw_body(t, d, px)
    if stamp:
        sl = stamp_layer(*stamp)
        t.alpha_composite(sl, (px - sl.width + 20, 10))
    return t

def place(canvas, t, top, angle):
    # 傾けて、影を付けて置く
    rot = t.rotate(angle, resample=Image.BICUBIC, expand=True)
    shadow = Image.new('RGBA', rot.size, (0, 0, 0, 0))
    shadow.putalpha(rot.split()[3].point(lambda a: a * 0.35))
    shadow = shadow.filter(ImageFilter.GaussianBlur(22))
    x = (W - rot.width) // 2
    canvas.alpha_composite(shadow, (x + 6, top + 22))
    canvas.alpha_composite(rot, (x, top))

def heading_body(head, sub):
    def draw(t, d, px):
        y = 70
        for ln in head.split('\n'):
            d.text((72, y), ln, font=head_font, fill=FACE + (255,))
            y += 126
        d.text((72, y + 18), sub, font=sub_font, fill=SOFT + (255,))
    return draw

def about_body(t, d, px):
    icon = Image.open(ICON).convert('RGB').resize((112, 112), Image.LANCZOS)
    m = Image.new('L', (112, 112), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 111, 111), radius=26, fill=255)
    t.paste(icon, (72, 64), m)
    d.text((210, 84), 'お出かけ手帳', font=noto(56, 800), fill=FACE + (255,))
    y = 230
    for ln in ['行きたいお店に、', 'ちゃんと行ける手帳']:
        d.text((72, y), ln, font=noto(84, 800), fill=FACE + (255,))
        y += 110
    y += 30
    d.line((72, y, px - 60, y), fill=RULE + (255,), width=3)
    y += 40
    for n, text in [('1', 'SNSで見つけたお店を保存'), ('2', 'ふたりが空いている日に予定を入れる'), ('3', '行った日の写真を、日付つきで残す')]:
        d.text((72, y - 10), n, font=barlow(64), fill=MINT + (255,))
        d.text((132, y), text, font=noto(40, 700), fill=FACE + (255,))
        y += 78

for i, (name, code, head, sub, top, angle) in enumerate(items):
    f = glob.glob(SRC + code + '.png') + glob.glob(SRC + code + '_*.png')
    shot = clean(Image.open(f[0]).convert('RGB')).resize((W, H), Image.LANCZOS)
    canvas = shot.convert('RGBA')
    if head is None:
        # 1 枚目: アプリ全体を言う大きな切符。日付印を押す
        t = ticket(1220, 760, i + 1, about_body, stamp=(104, 'お出かけ手帳', '26.12.06', -12))
    else:
        stamp = None  # 日付印の 1 枚は、画面の切符にもう押してある
        t = ticket(1220, 500, i + 1, heading_body(head, sub), stamp=stamp)
    place(canvas, t, top, angle)
    canvas.convert('RGB').save(OUT + name + '.png', optimize=True)
    print(name, canvas.size, os.path.getsize(OUT + name + '.png') // 1024, 'KB')
