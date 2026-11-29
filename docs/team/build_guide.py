#!/usr/bin/env python3
"""Build the PDF and Markdown guide from guide-content.json.
Run: python3 docs/team/build_guide.py
Requires reportlab. Uses Arial if available, otherwise Helvetica.
"""
from pathlib import Path
import json, re
from html import escape
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph, Table, TableStyle, Spacer, Flowable
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT=Path(__file__).resolve().parents[2]
DATA=json.loads((Path(__file__).parent/"guide-content.json").read_text())
OUT=ROOT/"output/pdf/pg-popgen-team-guide.pdf"
MD=Path(__file__).parent/"README.md"
OUT.parent.mkdir(parents=True,exist_ok=True)
W,H=A4
MARGIN=44
WIDTH=W-2*MARGIN
NAVY=colors.HexColor("#132D46")
TEAL=colors.HexColor("#087F8C")
INK=colors.HexColor("#233548")
MUTED=colors.HexColor("#536779")
RULE=colors.HexColor("#D7E2E8")
PALE=colors.HexColor("#EDF7F7")
FILL=colors.HexColor("#F5F8FA")
fontdir=Path("/System/Library/Fonts/Supplemental")
if (fontdir/"Arial.ttf").exists():
    pdfmetrics.registerFont(TTFont("Body",str(fontdir/"Arial.ttf")))
    pdfmetrics.registerFont(TTFont("BodyBold",str(fontdir/"Arial Bold.ttf")))
    pdfmetrics.registerFontFamily("Body",normal="Body",bold="BodyBold",italic="Body",boldItalic="BodyBold")
    FONT,BOLD="Body","BodyBold"
else:
    FONT,BOLD="Helvetica","Helvetica-Bold"
STYLES={
"title":ParagraphStyle("title",fontName=BOLD,fontSize=23,leading=27,textColor=NAVY,spaceAfter=7),
"subtitle":ParagraphStyle("subtitle",fontName=FONT,fontSize=10,leading=13.5,textColor=MUTED,spaceAfter=15),
"body":ParagraphStyle("body",fontName=FONT,fontSize=10.3,leading=14,textColor=INK,spaceAfter=9),
"heading":ParagraphStyle("heading",fontName=BOLD,fontSize=12,leading=15,textColor=TEAL,spaceBefore=6,spaceAfter=6),
"bullet":ParagraphStyle("bullet",fontName=FONT,fontSize=10.3,leading=14,textColor=INK,leftIndent=12,firstLineIndent=-9,spaceAfter=5),
"cell":ParagraphStyle("cell",fontName=FONT,fontSize=9.5,leading=12.5,textColor=INK),
"headcell":ParagraphStyle("headcell",fontName=BOLD,fontSize=9.3,leading=12,textColor=colors.white),
"calltitle":ParagraphStyle("calltitle",fontName=BOLD,fontSize=10.4,leading=13.5,textColor=TEAL,spaceAfter=4),
"callbody":ParagraphStyle("callbody",fontName=FONT,fontSize=10.1,leading=13.5,textColor=INK)
}
def rich(text):
    s=escape(text)
    s=re.sub(r"\*\*(.+?)\*\*",r"<b>\1</b>",s)
    s=re.sub(chr(96)+r"(.+?)"+chr(96),r'<font name="Courier">\1</font>',s)
    s=re.sub(r"(https://[^\s<]+)",r'<link href="\1" color="#087F8C">\1</link>',s)
    return s

class OwnershipDiagram(Flowable):
    def __init__(self):
        Flowable.__init__(self)
        self.width,self.height=WIDTH,193
    def draw(self):
        c=self.canv
        def node(x,y,w,h,title,owner):
            c.setFillColor(FILL);c.setStrokeColor(RULE)
            c.roundRect(x,y,w,h,5,fill=1,stroke=1)
            c.setFillColor(NAVY);c.setFont(BOLD,10.2)
            c.drawCentredString(x+w/2,y+h-17,title)
            c.setFont(FONT,9);c.setFillColor(TEAL)
            c.drawCentredString(x+w/2,y+10,owner)
        def arrow(points):
            c.setStrokeColor(TEAL);c.setLineWidth(1.2)
            path=c.beginPath();path.moveTo(*points[0])
            for xy in points[1:]:path.lineTo(*xy)
            c.drawPath(path)
            x,y=points[-1];x0,y0=points[-2]
            import math
            a=math.atan2(y-y0,x-x0);size=5
            q=c.beginPath();q.moveTo(x,y)
            q.lineTo(x-size*math.cos(a-.5),y-size*math.sin(a-.5))
            q.lineTo(x-size*math.cos(a+.5),y-size*math.sin(a+.5));q.close()
            c.setFillColor(TEAL);c.drawPath(q,fill=1,stroke=0)
        bw=198;right=WIDTH-bw
        node(0,140,bw,44,"Regions + DNA","YANIS")
        node(right,140,bw,44,"Species reference","Luqman")
        node((WIDTH-bw)/2,74,bw,44,"Genotype runs + matching","Mouaaz")
        node(0,8,bw,44,"Distance across chromosomes","Luqman")
        node(right,8,bw,44,"GIN pattern search","Harry")
        arrow([(bw,162),(right,162)])
        arrow([(80,140),(80,128),(WIDTH/2-45,128),(WIDTH/2-45,118)])
        arrow([(WIDTH-80,140),(WIDTH-80,128),(WIDTH/2+45,128),(WIDTH/2+45,118)])
        arrow([(WIDTH/2-45,74),(WIDTH/2-45,63),(100,63),(100,52)])
        arrow([(WIDTH/2+45,74),(WIDTH/2+45,63),(WIDTH-100,63),(WIDTH-100,52)])

def make_block(b):
    t=b["type"]
    if t=="p":return [Paragraph(rich(b["text"]),STYLES["body"])]
    if t=="h":return [Paragraph(rich(b["text"]),STYLES["heading"])]
    if t=="bullets":return [Paragraph("- "+rich(s),STYLES["bullet"]) for s in b["items"]]+[Spacer(1,3)]
    if t=="diagram":return [OwnershipDiagram(),Spacer(1,9)]
    if t=="code":return [Paragraph(rich(b["text"]).replace("\n","<br/>"),STYLES["body"])]
    if t=="callout":
        content=[Paragraph(rich(b["title"]),STYLES["calltitle"]),Paragraph(rich(b["text"]),STYLES["callbody"])]
        tb=Table([[content]],colWidths=[WIDTH])
        tb.setStyle(TableStyle([("BACKGROUND",(0,0),(-1,-1),PALE),("BOX",(0,0),(-1,-1),.5,RULE),("LEFTPADDING",(0,0),(-1,-1),12),("RIGHTPADDING",(0,0),(-1,-1),12),("TOPPADDING",(0,0),(-1,-1),10),("BOTTOMPADDING",(0,0),(-1,-1),10)]))
        return [tb,Spacer(1,11)]
    if t=="table":
        rows=[[Paragraph(rich(x),STYLES["headcell"]) for x in b["headers"]]]
        rows += [[Paragraph(rich(x),STYLES["cell"]) for x in row] for row in b["rows"]]
        tb=Table(rows,colWidths=[WIDTH*x for x in b["widths"]],hAlign="LEFT")
        tb.setStyle(TableStyle([("BACKGROUND",(0,0),(-1,0),NAVY),("ROWBACKGROUNDS",(0,1),(-1,-1),[colors.white,FILL]),("LINEBELOW",(0,0),(-1,-1),.4,RULE),("VALIGN",(0,0),(-1,-1),"TOP"),("LEFTPADDING",(0,0),(-1,-1),8),("RIGHTPADDING",(0,0),(-1,-1),8),("TOPPADDING",(0,0),(-1,-1),7),("BOTTOMPADDING",(0,0),(-1,-1),7)]))
        return [tb,Spacer(1,11)]
    raise ValueError(t)

def markdown_source():
    fence=chr(96)*3
    lines=["# Four-person implementation and learning guide","",
      f"**Version {DATA['version']} | 29 November 2026 | Proposed work split**","",
      "[Download the PDF](../../output/pdf/pg-popgen-team-guide.pdf) | [Project overview](../../README.md)","",
      "This is a proposed assignment plan, not completed implementation or team approval. Each person owns a component and teaches it; everyone learns the complete system.",""]
    for n,page in enumerate(DATA["pages"],1):
        lines.extend([f"## {n}. {page['title']}","",f"*{page['subtitle']}*",""])
        for b in page["blocks"]:
            t=b["type"]
            if t=="p":lines.extend([b["text"],""])
            elif t=="h":lines.extend(["### "+b["text"],""])
            elif t=="bullets":lines.extend(["- "+s for s in b["items"]]+[""])
            elif t=="table":
                clean=lambda s:s.replace("|","\\|").replace("\n"," ")
                lines += ["| "+" | ".join(map(clean,b["headers"]))+" |","| "+" | ".join("---" for _ in b["headers"])+" |"]
                lines += ["| "+" | ".join(map(clean,r))+" |" for r in b["rows"]]+[""]
            elif t=="callout":lines.extend(["> **"+b["title"]+"**","","> "+b["text"],""])
            elif t=="diagram":
                lines.extend([fence+"mermaid","flowchart TD",'    A["YANIS: regions + DNA"] --> B["Luqman: reference"]','    A --> C["Mouaaz: genotype runs + matching"]','    B --> C','    C --> D["Luqman: distance"]','    C --> E["Harry: GIN search"]',fence,""])
            elif t=="code":lines.extend([fence,b["text"],fence,""])
    lines += ["## Editing and rebuilding","","Edit guide-content.json, then run python3 docs/team/build_guide.py from the repository root. Requires ReportLab; regenerates this Markdown and the PDF. Update the JSON source instead of editing generated sections independently.","",
              "This guide refines the initial architecture with owner-specific headers and ordered SQL fragments. All implementation files are still planned. Shared-interface decisions remain subject to C0 agreement.",""]
    MD.write_text("\n".join(lines))

def build_pdf():
    cv=canvas.Canvas(str(OUT),pagesize=A4,pageCompression=1,invariant=1)
    cv.setTitle(DATA["title"]);cv.setAuthor("pg-popgen team");cv.setSubject("Assignments, module contracts, integration and learning")
    measurements=[];total=len(DATA["pages"])
    for n,page in enumerate(DATA["pages"],1):
        cv.setFillColor(TEAL);cv.rect(0,H-8,W,8,fill=1,stroke=0)
        cv.setFillColor(MUTED);cv.setFont(BOLD,9);cv.drawString(MARGIN,H-35,page["section"])
        cv.setFont(FONT,9);cv.drawRightString(W-MARGIN,H-35,"INFO-H417 / 2026-2027")
        cv.bookmarkPage(f"page{n}");cv.addOutlineEntry(page["section"]+": "+page["title"],f"page{n}",level=0)
        y=H-62
        flows=[Paragraph(rich(page["title"]),STYLES["title"]),Paragraph(rich(page["subtitle"]),STYLES["subtitle"])]
        for b in page["blocks"]:flows+=make_block(b)
        for f in flows:
            y-=f.getSpaceBefore()
            fw,fh=f.wrap(WIDTH,10000)
            y-=fh
            if y<49:raise ValueError(f"Page {n} overflows: y={y:.1f}, block={getattr(f,'text',type(f).__name__)}")
            f.drawOn(cv,MARGIN,y);y-=f.getSpaceAfter()
        measurements.append({"page":n,"bottom_content_y":round(y,1),"title":page["title"]})
        cv.setStrokeColor(RULE);cv.line(MARGIN,36,W-MARGIN,36)
        cv.setFillColor(MUTED);cv.setFont(FONT,8.2)
        cv.drawString(MARGIN,23,f"pg-popgen  |  Team guide {DATA['version']}  |  Planning, not implementation")
        cv.drawRightString(W-MARGIN,23,f"{n} / {total}");cv.showPage()
    cv.save()
    print(json.dumps(measurements,indent=2));print(f"Saved {OUT}")

if __name__=="__main__":
    markdown_source()
    build_pdf()
