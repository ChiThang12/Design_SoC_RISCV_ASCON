#!/usr/bin/env python3
"""Render the competition-report Markdown into a Vietnamese PDF.

Requires reportlab, installed only in a temporary virtual environment by the
generation command. This script intentionally stays with the report source.
"""
from __future__ import annotations

import re
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (
    Image,
    KeepTogether,
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "EcoSecure_Gateway_Competition_Report.md"
OUTPUT = ROOT / "EcoSecure_Gateway_Competition_Report.pdf"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def inline(text: str) -> str:
    text = text.strip()
    text = re.sub(r"`([^`]+)`", r"<font name='DejaVuSansMono'>\1</font>", text)
    text = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", text)
    text = text.replace("&", "&amp;").replace("&amp;lt;", "&lt;").replace("&amp;gt;", "&gt;")
    return text


def parse_table(lines: list[str]) -> list[list[str]]:
    rows = []
    for line in lines:
        cells = [inline(c) for c in line.strip().strip("|").split("|")]
        if all(re.fullmatch(r"\s*:?-{3,}:?\s*", re.sub("<[^>]+>", "", c)) for c in cells):
            continue
        rows.append(cells)
    return rows


def footer(canvas, doc):
    canvas.saveState()
    canvas.setFont("DejaVuSans", 8)
    canvas.setFillColor(colors.HexColor("#5B6470"))
    canvas.drawString(1.55 * cm, 1.05 * cm, "EcoSecure Gateway — Báo cáo kỹ thuật dự thi")
    canvas.drawRightString(A4[0] - 1.55 * cm, 1.05 * cm, f"Trang {doc.page}")
    canvas.restoreState()


def main():
    pdfmetrics.registerFont(TTFont("DejaVuSans", FONT))
    pdfmetrics.registerFont(TTFont("DejaVuSans-Bold", FONT_BOLD))
    pdfmetrics.registerFont(TTFont("DejaVuSansMono", "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"))
    styles = getSampleStyleSheet()
    title = ParagraphStyle("TitleVN", parent=styles["Title"], fontName="DejaVuSans-Bold", fontSize=19, leading=25, alignment=TA_CENTER, textColor=colors.HexColor("#15395B"), spaceAfter=10)
    h1 = ParagraphStyle("H1VN", parent=styles["Heading1"], fontName="DejaVuSans-Bold", fontSize=14, leading=18, textColor=colors.HexColor("#15395B"), spaceBefore=13, spaceAfter=7)
    h2 = ParagraphStyle("H2VN", parent=styles["Heading2"], fontName="DejaVuSans-Bold", fontSize=11.5, leading=15, textColor=colors.HexColor("#236192"), spaceBefore=9, spaceAfter=5)
    body = ParagraphStyle("BodyVN", parent=styles["BodyText"], fontName="DejaVuSans", fontSize=9.2, leading=14, alignment=TA_JUSTIFY, spaceAfter=5)
    bullet = ParagraphStyle("BulletVN", parent=body, leftIndent=13, firstLineIndent=-8, bulletIndent=2)
    code = ParagraphStyle("CodeVN", parent=body, fontName="DejaVuSansMono", fontSize=8.3, leading=11, leftIndent=12, backColor=colors.HexColor("#F3F6F8"), borderPadding=5)

    story = []
    lines = SOURCE.read_text(encoding="utf-8").splitlines()
    i = 0
    while i < len(lines):
        line = lines[i]
        if not line.strip() or line.strip() == "---":
            i += 1
            continue
        if line.startswith("# "):
            story.append(Spacer(1, 1.2 * cm))
            story.append(Paragraph(inline(line[2:]), title))
            story.append(Spacer(1, 0.25 * cm))
        elif line.startswith("## "):
            story.append(Paragraph(inline(line[3:]), h1))
        elif line.startswith("### "):
            story.append(Paragraph(inline(line[4:]), h2))
        elif line.startswith("!["):
            match = re.match(r"!\[([^]]+)\]\((.+)\)", line)
            if match:
                caption, relative_path = match.groups()
                image_path = ROOT / relative_path
                image = Image(str(image_path))
                max_width, max_height = 16.3 * cm, 14.8 * cm
                scale = min(max_width / image.imageWidth, max_height / image.imageHeight)
                image.drawWidth = image.imageWidth * scale
                image.drawHeight = image.imageHeight * scale
                story.append(Spacer(1, 0.1 * cm))
                story.append(image)
                story.append(Paragraph(caption, ParagraphStyle("CaptionVN", parent=body, alignment=TA_CENTER, fontSize=8.4, leading=11, textColor=colors.HexColor("#435463"))))
                story.append(Spacer(1, 0.18 * cm))
        elif line.startswith("|"):
            table_lines = []
            while i < len(lines) and lines[i].startswith("|"):
                table_lines.append(lines[i])
                i += 1
            rows = parse_table(table_lines)
            pdata = [[Paragraph(cell, body) for cell in row] for row in rows]
            widths = [16.5 * cm / len(rows[0])] * len(rows[0])
            table = Table(pdata, colWidths=widths, repeatRows=1, hAlign="LEFT")
            table.setStyle(TableStyle([
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1F4E78")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTNAME", (0, 0), (-1, 0), "DejaVuSans-Bold"),
                ("GRID", (0, 0), (-1, -1), 0.35, colors.HexColor("#C9D4DF")),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F3F7FA")]),
                ("LEFTPADDING", (0, 0), (-1, -1), 5),
                ("RIGHTPADDING", (0, 0), (-1, -1), 5),
                ("TOPPADDING", (0, 0), (-1, -1), 5),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
            ]))
            story.append(table)
            story.append(Spacer(1, 0.18 * cm))
            continue
        elif line.startswith("```text") or line.startswith("```verilog"):
            block = []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                block.append(lines[i])
                i += 1
            story.append(Paragraph("<br/>".join(inline(x) for x in block), code))
        elif line.startswith("`") and line.endswith("`"):
            story.append(Paragraph(inline(line), code))
        elif re.match(r"^\d+\. ", line):
            story.append(Paragraph(inline(line), bullet, bulletText="•"))
        elif line.startswith("- "):
            story.append(Paragraph(inline(line[2:]), bullet, bulletText="•"))
        else:
            story.append(Paragraph(inline(line), body))
        i += 1

    doc = SimpleDocTemplate(str(OUTPUT), pagesize=A4, leftMargin=1.55 * cm, rightMargin=1.55 * cm, topMargin=1.5 * cm, bottomMargin=1.65 * cm, title="EcoSecure Gateway — Báo cáo kỹ thuật dự thi", author="EcoSecure Gateway Team")
    doc.build(story, onFirstPage=footer, onLaterPages=footer)
    print(OUTPUT)


if __name__ == "__main__":
    main()
