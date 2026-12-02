# App Store のスクリーンショット (ja) を作る。画面の写真に、見出しの文を付けて 1320x2868 (6.9 インチ) にする。
# 使い方: python3 make_store_screenshots.py <画面の写真のフォルダ (screen-gallery の png/)> [出力先]
# 画面の写真は、見本のデータで撮った画面ギャラリー (リポジトリには入れていない) から選ぶ。
# 見出しの文・使う画面・順番は、下の items を直して作り直す。文字は macOS のヒラギノ角ゴ。
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
SRC=sys.argv[1].rstrip('/')+'/'
OUT=(sys.argv[2] if len(sys.argv)>2 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'screenshots','ja')).rstrip('/')+'/'
os.makedirs(OUT,exist_ok=True)
W,H=1320,2868
BG=(169,90,68)
font=ImageFont.truetype('/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc',92)
items=[
 ('01_places','P01','次のデートは、\nふたりの「行きたい」から'),
 ('02_free_days','P16','ふたりが空いている日から\nデートの日を決める'),
 ('03_album','M09','デートの写真は、\nふたりのアルバムに'),
 ('04_save','P36','気になるお店は、\nリンクからすぐ保存'),
 ('05_home','H01','次のおでかけと、\n今日の質問がひと目で'),
 ('06_calendar','C01','ふたりの予定と記念日を、\nカレンダーで'),
 ('07_memory','M26','残したい写真だけを\n選んで思い出に'),
 ('08_map','M08','行った場所を、\n地図で振り返る'),
]
for name,code,head in items:
    f=glob.glob(SRC+code+'_*.png')[0]
    shot=Image.open(f).convert('RGB')
    top=470
    h=H-top; w=round(shot.width*h/shot.height)
    shot=shot.resize((w,h),Image.LANCZOS)
    x=(W-w)//2
    canvas=Image.new('RGB',(W,H),BG)
    # shadow
    sh=Image.new('RGBA',(W,H),(0,0,0,0))
    ImageDraw.Draw(sh).rounded_rectangle((x,top,x+w,H+80),radius=64,fill=(0,0,0,70))
    sh=sh.filter(ImageFilter.GaussianBlur(24))
    canvas.paste(sh,(0,0),sh)
    mask=Image.new('L',(w,h),0)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,w,h+200),radius=64,fill=255)
    canvas.paste(shot,(x,top),mask)
    d=ImageDraw.Draw(canvas)
    lines=head.split('\n')
    lh=118
    y=(top-lh*len(lines))//2+8
    for ln in lines:
        tw=d.textlength(ln,font=font)
        d.text(((W-tw)/2,y),ln,font=font,fill=(255,255,255))
        y+=lh
    canvas.save(OUT+name+'.png',optimize=True)
    print(name,canvas.size,os.path.getsize(OUT+name+'.png')//1024,'KB')
