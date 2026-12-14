import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.File;
import java.nio.file.*;
import java.util.*;
import java.util.List;
import java.util.regex.*;
import javax.imageio.ImageIO;

// Mock-up of Winhoo cells on an Edge 1040 (282 x 470, 156 ppi), night mode.
// Replicates ZoomPageView/BigDigits/WindCell layout rules; variants change the label and digit-size rules.
// Usage: java UiMock.java DigitGlyphs.mc DejaVu.ttf BarlowSemiCond.ttf mygahoo.jpg outDir
public class UiMock {
    static final int W = 282, H = 470, PAD = 6;
    static final double PPI = 156.0, S = 1.6;
    static String CHARS;
    static int CAP;
    static int[] ADV;
    static List<List<int[]>> OUTER = new ArrayList<>(), HOLES = new ArrayList<>();
    static Font dejavu, barlow, cjk;
    static final Color FG = Color.WHITE, BG = Color.BLACK, SUB = new Color(0xAAAAAA), GRID = new Color(0x555555);
    static final Map<String, Double> PT = Map.of("xtiny", 5.492, "tiny", 7.3227, "small", 8.5431, "medium", 9.7635, "large", 15.8658);

    // Variant: 0 = now, 1 = A (built-in font, bigger, white), 2 = B (Barlow label font, white)
    record Variant(int kind, String title, String note, boolean day) {}
    static int curKind = 0;      // variant being drawn (side margin rule)
    static Color fg = Color.WHITE, bg = Color.BLACK, sub = new Color(0xAAAAAA), grid = new Color(0x555555);

    public static void main(String[] a) throws Exception {
        loadGlyphs(Paths.get(a[0]));
        dejavu = Font.createFont(Font.TRUETYPE_FONT, new File(a[1]));
        barlow = Font.createFont(Font.TRUETYPE_FONT, new File(a[2]));
        BufferedImage photo = ImageIO.read(new File(a[3]));
        File out = new File(a[4]);
        out.mkdirs();
        cjk = new Font("PingFang TC", Font.PLAIN, 12);
        if (!cjk.getFamily().startsWith("PingFang")) {
            cjk = new Font("Heiti TC", Font.PLAIN, 12);
        }
        System.out.println("cjk font: " + cjk.getFamily() + ", glyph lines " + OUTER.size() + "/" + HOLES.size());

        Variant[] vs = {
            new Variant(0, "現在", "標籤小、灰色｜數字每格各算大小", false),
            new Variant(1, "A　標籤放大、數字一樣大", "數字照三位數塞滿格子", false),
            new Variant(3, "C　學 MyGahoo 的排法", "數字一樣高（888.8 放得下，時間類縮小）、最上面一格加高", false),
        };
        Variant cDay = new Variant(3, "C　白天", "同 C，白底", true);
        String[] p2Labels = {"W 3S", "KPH", "WIND KPH", "BPM", "RPM", "KM", "RIDE T.", "ASC M", "DI2 %"};
        String[] p2Tpl = {"888", "88.8", null, "188", "188", "888.8", "8:88:88", "8888", "888"};
        String[] p2Pre = {"n/a", "n/a", "21", "n/a", "n/a", "n/a", "0:00", "n/a", "n/a"};
        String[] p2Ride = {"245", "36.8", "21", "152", "88", "53.2", "1:47:26", "638", "70"};
        String[] p1Labels = {"LAP W", "LAP T.", "LAP BPM", "NP", "W/KG", "GEAR", "SUNSET"};
        String[] p1Tpl = {"888", "88:88", "188", "888", "8.8", "88/88", "88:88"};
        String[] p1Pre = {"n/a", "0:00", "n/a", "n/a", "n/a", "n/a", "n/a"};
        String[] p1Ride = {"238", "12:34", "152", "231", "3.4", "52/17", "17:12"};

        sheet(new File(out, "page-9cells.png"), "你照片 2 那一頁（9 格）", 6, vs, cDay, p2Labels, p2Tpl, p2Pre, p2Ride, null);
        sheet(new File(out, "page-7cells.png"), "你照片 1 那一頁（7 格）", 5, vs, cDay, p1Labels, p1Tpl, p1Pre, p1Ride, photo);
        windLegend(new File(out, "wind-chevrons.png"));
    }

    // ---------------------------------------------------------------- sheet

    static void sheet(File f, String title, int level, Variant[] vs, Variant extra, String[] labels, String[] tpl,
                      String[] pre, String[] ride, BufferedImage photo) throws Exception {
        int pw = (int) (W * S), ph = (int) (H * S), gap = 36, capH = 70, rowHead = 50, top = 70;
        int cols = vs.length + 1;
        int sheetW = gap + cols * (pw + gap);
        int sheetH = top + 2 * (rowHead + capH + ph + gap);
        BufferedImage img = new BufferedImage(sheetW, sheetH, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        hints(g);
        g.setColor(new Color(0xF4F4F4));
        g.fillRect(0, 0, sheetW, sheetH);
        g.setColor(Color.BLACK);
        g.setFont(cjk.deriveFont(Font.BOLD, 34f));
        g.drawString(title + "　Edge 1040（前三欄夜間，和你的照片一樣）", gap, 50);
        for (int row = 0; row < 2; row++) {
            int y0 = top + row * (rowHead + capH + ph + gap);
            g.setColor(new Color(0x333333));
            g.setFont(cjk.deriveFont(Font.BOLD, 26f));
            g.drawString(row == 0 ? "騎乘前（照片裡的狀態）" : "騎乘中（示意數字）", gap, y0 + 34);
            for (int i = 0; i < vs.length; i++) {
                int x0 = gap + i * (pw + gap);
                caption(g, x0, y0 + rowHead, vs[i].title(), vs[i].note());
                BufferedImage screen = screen(vs[i], level, labels, tpl, row == 0 ? pre : ride, row == 0);
                g.drawImage(screen, x0, y0 + rowHead + capH, pw, ph, null);
                g.setColor(new Color(0x999999));
                g.drawRect(x0 - 1, y0 + rowHead + capH - 1, pw + 1, ph + 1);
            }
            int x0 = gap + vs.length * (pw + gap);
            if (photo != null && row == 0) {
                caption(g, x0, y0 + rowHead, "MyGahoo（你的照片 3）", "只當參考");
                // Screen area of the photo (1500 x 2000): crop to the display.
                int cx = 150, cy = 440, cw = 930, ch = 1530;
                g.drawImage(photo.getSubimage(cx, cy, cw, ch), x0, y0 + rowHead + capH, pw, ph, null);
            } else {
                caption(g, x0, y0 + rowHead, extra.title(), extra.note());
                g.drawImage(screen(extra, level, labels, tpl, row == 0 ? pre : ride, row == 0), x0, y0 + rowHead + capH, pw, ph, null);
                g.setColor(new Color(0x999999));
                g.drawRect(x0 - 1, y0 + rowHead + capH - 1, pw + 1, ph + 1);
            }
        }
        g.dispose();
        ImageIO.write(img, "png", f);
        System.out.println("wrote " + f.getName() + " " + sheetW + "x" + sheetH);
    }

    static void caption(Graphics2D g, int x, int y, String t, String note) {
        g.setColor(Color.BLACK);
        g.setFont(cjk.deriveFont(Font.BOLD, 24f));
        g.drawString(t, x, y + 26);
        g.setColor(new Color(0x555555));
        g.setFont(cjk.deriveFont(Font.PLAIN, 17f));
        g.drawString(note, x, y + 54);
    }

    static void hints(Graphics2D g) {
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_FRACTIONALMETRICS, RenderingHints.VALUE_FRACTIONALMETRICS_ON);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
    }

    // ---------------------------------------------------------------- one screen

    static BufferedImage screen(Variant v, int level, String[] labels, String[] tpl, String[] values, boolean preRide) {
        int sw = (int) (W * S), sh = (int) (H * S);
        BufferedImage img = new BufferedImage(sw, sh, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        hints(g);
        g.scale(S, S);
        curKind = v.kind();
        fg = v.day() ? Color.BLACK : Color.WHITE;
        bg = v.day() ? Color.WHITE : Color.BLACK;
        sub = v.day() ? new Color(0x555555) : new Color(0xAAAAAA);
        grid = v.day() ? new Color(0xAAAAAA) : new Color(0x555555);
        g.setColor(bg);
        g.fillRect(0, 0, W, H);
        List<int[]> cells = cells(level, 0, 0, W, H, v.kind() == 3 ? 1.5 : 1.0);
        int rowH = cells.get(cells.size() > 1 ? 1 : 0)[3];
        if (preRide) {
            Font lf0 = labelFont(v, cells.get(1)[3], rowH, g);
            int lh = fontHeight(lf0, g), maxH = cells.get(1)[3] - lh - 4;
            System.out.println(v.kind() + " level" + level + " row " + rowH + " label " + lf0.getFontName() + " " + lf0.getSize2D()
                + "px h" + lh + " half-cell digits " + (v.kind() == 0 ? "per field" : smallH(cells.get(1)[2], maxH))
                + " top digits " + fitHeight("888", W, cells.get(0)[3] - fontHeight(labelFont(v, cells.get(0)[3], rowH, g), g) - 4, v.kind() == 0 ? 75 : 85));
        }
        for (int i = 0; i < cells.size(); i++) {
            int[] c = cells.get(i);
            Font lf = labelFont(v, c[3], rowH, g);
            Color lc = v.kind() == 0 ? sub : fg;
            String value = values[i];
            if (v.kind() != 0 && preRide && ("RIDE T.".equals(labels[i]) || "LAP T.".equals(labels[i]))) {
                value = "--:--";
            }
            if (tpl[i] == null && v.kind() == 3) {
                if (preRide) {
                    windArrowCell(g, c, labels[i], "21", lf, lc, 1, 240 + 180, true, fg);
                } else {
                    windArrowCell(g, c, labels[i], "12", lf, lc, 0, 30 + 180, false, HEAD);
                }
            } else if (tpl[i] == null) {
                windNorth(g, c, labels[i], value, lf, lc, v);
            } else {
                valueCell(g, c, labels[i], tpl[i], value, lf, lc, v);
            }
        }
        g.setColor(grid);
        g.setStroke(new BasicStroke(1f));
        for (int i = 1; i < cells.size(); i++) {
            int[] c = cells.get(i);
            int x1 = c[0] > 0 ? c[0] + PAD : c[0];
            int x2 = c[0] + c[2] < W ? c[0] + c[2] - PAD : c[0] + c[2];
            g.draw(new Line2D.Double(x1, c[1] + 0.5, x2, c[1] + 0.5));
        }
        g.dispose();
        return img;
    }

    static Font dejavuAt(String name) {
        return dejavu.deriveFont((float) (PT.get(name) * PPI / 72.0));
    }

    // now: ZoomLayout.labelFont (tiny from 150 px, else xtiny). A: two steps up, chosen per page row height.
    // B: Barlow Semi Condensed with the same cap height as A.
    static Font labelFont(Variant v, int ch, int rowH, Graphics2D g) {
        if (v.kind() == 0) {
            return dejavuAt(ch >= 150 ? "tiny" : "xtiny");
        }
        Font a = dejavuAt("xtiny");
        for (String n : new String[]{"medium", "small", "tiny"}) {
            if (fontHeight(dejavuAt(n), g) <= rowH * 28 / 100) {
                a = dejavuAt(n);
                break;
            }
        }
        if (v.kind() != 2) {   // A and C: built-in font
            return a;
        }
        double capA = capHeight(a, g);
        double capB1 = capHeight(barlow.deriveFont(100f), g) / 100.0;
        return barlow.deriveFont((float) (capA / capB1));
    }

    static double capHeight(Font f, Graphics2D g) {
        return f.createGlyphVector(g.getFontRenderContext(), "H").getVisualBounds().getHeight();
    }

    static int fontHeight(Font f, Graphics2D g) {
        FontMetrics fm = g.getFontMetrics(f);
        return fm.getAscent() + fm.getDescent();
    }

    static void drawTextRight(Graphics2D g, Font f, Color c, int xRight, int yTop, String t) {
        FontMetrics fm = g.getFontMetrics(f);
        g.setFont(f);
        g.setColor(c);
        g.drawString(t, (float) (xRight - fm.getStringBounds(t, g).getWidth()), (float) (yTop + fm.getAscent()));
    }

    static void valueCell(Graphics2D g, int[] c, String label, String tpl, String value, Font lf, Color lc, Variant v) {
        int x = c[0], y = c[1], cw = c[2], ch = c[3];
        drawTextRight(g, lf, lc, x + cw - sideMargin(cw), y + 2, label);
        int labelH = fontHeight(lf, g);
        int margin = sideMargin(cw);
        int maxH = ch - labelH - 4;
        int bottom = Math.max(ch / 25, 4);
        int h;
        if (v.kind() == 0) {
            String widest = units("n/a") > units(tpl) ? "n/a" : tpl;
            h = fitHeight(widest, cw, maxH, 75);
        } else if (cw >= W) {
            h = fitHeight("888", cw, maxH, 85); // the full-width cell: as big as fits
        } else {
            h = smallH(cw, maxH);               // one height for every half-width cell
        }
        h = fitTo(value, h, innerWidth(cw));
        drawDigits(g, x + cw - margin - width(value, h), y + ch - bottom - h, value, h, fg, bg);
    }

    // WindCell.drawNorth: ring with the wind-from triangle and "N", then the wind speed.
    static void windNorth(Graphics2D g, int[] c, String label, String num, Font lf, Color lc, Variant v) {
        int x = c[0], y = c[1], cw = c[2], ch = c[3];
        drawTextRight(g, lf, lc, x + cw - sideMargin(cw), y + 2, label);
        int ay = y + fontHeight(lf, g);
        int mainH = y + ch - ay;
        int r = Math.min((int) (mainH * 0.36), cw / 7);
        r = Math.max(r, 8);
        int reach = (int) (r * 1.2);
        int cy = ay + mainH / 2;
        Font xt = dejavuAt("xtiny");
        int nH = fontHeight(xt, g);
        FontMetrics fm = g.getFontMetrics(xt);
        int nHalf = (int) fm.getStringBounds("N", g).getWidth() / 2;
        int labelLeft = x + cw - PAD - (int) g.getFontMetrics(lf).getStringBounds(label, g).getWidth();
        while (r > 8) {
            int top = cy - r - 2 - nH;
            if (top >= y && (top >= ay || x + PAD + 2 + reach + nHalf <= labelLeft)) {
                break;
            }
            r--;
            reach = (int) (r * 1.2);
        }
        int cx = x + PAD + 2 + reach;
        g.setColor(fg);
        g.setStroke(new BasicStroke(r >= 30 ? 3f : 2f));
        g.draw(new Ellipse2D.Double(cx - r, cy - r, 2 * r, 2 * r));
        double ang = Math.toRadians(60), ts = Math.max(6, r * 0.45);
        double px = cx + r * Math.sin(ang), py = cy - r * Math.cos(ang);
        Path2D tri = new Path2D.Double();
        tri.moveTo(px + ts * Math.cos(ang), py + ts * Math.sin(ang));
        tri.lineTo(px - ts * 0.6 * Math.sin(ang) - ts * 0.4 * Math.cos(ang), py + ts * 0.6 * Math.cos(ang) - ts * 0.4 * Math.sin(ang));
        tri.lineTo(px + ts * 0.6 * Math.sin(ang) - ts * 0.4 * Math.cos(ang), py - ts * 0.6 * Math.cos(ang) - ts * 0.4 * Math.sin(ang));
        tri.closePath();
        g.fill(tri);
        g.setFont(xt);
        g.drawString("N", (float) (cx - fm.getStringBounds("N", g).getWidth() / 2), (float) (cy - r - 2 - nH + fm.getAscent()));
        int tx = x + PAD + 2 + 2 * reach + 8;
        int room = cw - (PAD + 2 + 2 * reach + 8 + sideMargin(cw));
        int target = v.kind() == 0 ? fitHeight("888", cw, mainH, 75) : smallH(cw, mainH);
        int h = target;
        if (width(num, h) > room) {
            h = heightForWidth(num, room);
        }
        drawDigits(g, tx, ay + (mainH - h) / 2, num, h, fg, bg);
    }

    // ---------------------------------------------------------------- ZoomLayout.cells

    static List<int[]> cells(int level, int x, int y, int w, int h, double topWeight) {
        int[] counts = {1, 2, 3, 5, 7, 9};
        int count = counts[level - 1];
        List<Integer> rows = new ArrayList<>();
        if (count == 2) {
            rows.add(1);
            rows.add(1);
        } else {
            rows.add(1);
            for (int left = count - 1; left > 0; left -= 2) {
                rows.add(2);
            }
        }
        int n = rows.size();
        int rowH = topWeight == 1.0 ? h / n : (int) (h / (n - 1 + topWeight));
        int firstH = topWeight == 1.0 ? rowH : (n == 1 ? h : h - rowH * (n - 1));  // weighted: the top row takes the rest
        List<int[]> out = new ArrayList<>();
        for (int r = 0; r < n; r++) {
            int top = r == 0 ? y : y + firstH + (r - 1) * rowH;
            int rh = r == 0 ? firstH : (r == n - 1 ? y + h - top : rowH);     // equal rows: the last row takes the rest
            if (rows.get(r) == 1) {
                out.add(new int[]{x, top, w, rh});
            } else {
                int lw = w / 2;
                out.add(new int[]{x, top, lw, rh});
                out.add(new int[]{x + lw, top, w - lw, rh});
            }
        }
        return out;
    }

    // ---------------------------------------------------------------- BigDigits

    static void loadGlyphs(Path p) throws Exception {
        String s = Files.readString(p);
        Matcher m = Pattern.compile("const CHARS = \"([^\"]*)\"").matcher(s);
        m.find();
        CHARS = m.group(1);
        m = Pattern.compile("const CAP = (\\d+)").matcher(s);
        m.find();
        CAP = Integer.parseInt(m.group(1));
        m = Pattern.compile("const ADVANCE = \\[([^\\]]*)\\]").matcher(s);
        m.find();
        ADV = Arrays.stream(m.group(1).split(",")).map(String::trim).mapToInt(Integer::parseInt).toArray();
        parseSection(s, "const OUTER = [", OUTER);
        parseSection(s, "const HOLES = [", HOLES);
    }

    static void parseSection(String s, String start, List<List<int[]>> into) {
        int i = s.indexOf(start);
        int j = s.indexOf("\n    ] as Array", i);
        List<int[]> contours = new ArrayList<>();
        for (String line : s.substring(s.indexOf("\n", i) + 1, j).split("\n")) {
            Matcher m = Pattern.compile("\\[([0-9,\\s]+)\\]b").matcher(line);
            while (m.find()) {
                contours.add(Arrays.stream(m.group(1).split(",")).map(String::trim).mapToInt(Integer::parseInt).toArray());
            }
            if (line.contains("// '")) {   // a glyph's contours may span lines; the comment ends the glyph
                into.add(contours);
                contours = new ArrayList<>();
            }
        }
    }

    static int units(String t) {
        int sum = 0, fraction = 0;
        boolean afterDot = false;
        for (char ch : t.toCharArray()) {
            int gi = CHARS.indexOf(ch);
            if (gi == 10) {
                afterDot = true;
            } else if (gi >= 0) {
                if (afterDot) {
                    fraction += ADV[gi];
                } else {
                    sum += ADV[gi];
                }
            }
        }
        return sum + fraction * 60 / 100;
    }

    static int width(String t, int h) { return units(t) * h / CAP; }
    static int sideMargin(int cw) { if (curKind == 3) { return PAD; } int m = cw * 8 / 100; return m < 6 ? 6 : m; }

    static final Color HEAD = new Color(0xEF9F27), TAIL = new Color(0x1D9E75), CROSS = new Color(0x378ADD);

    // C wind cell: one arrow pointing where the wind blows, ▶ below 20 km/h and ➤ from 20 km/h. Relative to
    // travel with heading up (mode 0), or north-up before the ride has a heading (mode 1, with an "N").
    // mode 2 = calm ("無風" in the number's place), 3 = no data ("n/a", no arrow).
    // The arrow fits a circle of diameter s, left of a two-digit number and below the label, so turning or a
    // one-digit number never resizes it.
    static void windArrowCell(Graphics2D g, int[] c, String label, String num, Font lf, Color lc, int mode,
                              double flowDeg, boolean strong, Color col) {
        int x = c[0], y = c[1], cw = c[2], ch = c[3];
        int margin = sideMargin(cw);
        drawTextRight(g, lf, lc, x + cw - margin, y + 2, label);
        int labelH = fontHeight(lf, g);
        int maxH = ch - labelH - 4;
        int bottom = Math.max(ch / 25, 4);
        int h = smallH(cw, maxH);
        if (mode == 2) {
            Font f = cjk.deriveFont(Font.BOLD, (float) (h * 0.62));
            FontMetrics fm = g.getFontMetrics(f);
            g.setFont(f);
            g.setColor(lc);
            g.drawString("無風", (float) (x + cw - margin - fm.stringWidth("無風")), (float) (y + ch - bottom - fm.getDescent()));
            return;
        }
        if (mode == 3) {
            int nh = fitTo(num, h, innerWidth(cw));
            drawDigits(g, x + cw - margin - width(num, nh), y + ch - bottom - nh, num, nh, fg, bg);
            return;
        }
        int slot = width("88", h);
        int nh = fitTo(num, h, slot);
        drawDigits(g, x + cw - margin - width(num, nh), y + ch - bottom - nh, num, nh, fg, bg);
        int room = cw - 2 * margin - slot - 8;
        int top = y + labelH + 2;
        int iconH = y + ch - bottom - top;
        double s = Math.min(room, iconH);
        drawArrow(g, x + margin + room / 2.0, top + iconH / 2.0, s, flowDeg, strong, col);
        if (mode == 1) {
            Font xt = dejavuAt("xtiny");
            FontMetrics fm = g.getFontMetrics(xt);
            g.setFont(xt);
            g.setColor(lc);
            // Centred above the arrow, in the label row's free left part.
            g.drawString("N", (float) (x + margin + room / 2.0 - fm.stringWidth("N") / 2.0), (float) (y + 2 + fm.getAscent()));
        }
    }

    // ▶ (weak) or ➤ (strong), inscribed in a circle of diameter s; the tip points along flowDeg
    // (screen angle: 0 = up, clockwise). ▶ is a slim triangle (width 0.62 of its length: an equilateral one
    // looks the same every 120 degrees, so its tip can't be read once it turns); ➤ is a broad notched dart.
    static void drawArrow(Graphics2D g, double cx, double cy, double s, double flowDeg, boolean strong, Color col) {
        double r = s / 2;
        double[][] pts = strong
            ? new double[][]{{0, -r}, {0.720 * r, 0.694 * r}, {0, 0.101 * r}, {-0.720 * r, 0.694 * r}}
            : new double[][]{{0, -r}, {0.566 * r, 0.825 * r}, {-0.566 * r, 0.825 * r}};
        double a = Math.toRadians(flowDeg), cos = Math.cos(a), sin = Math.sin(a);
        Path2D p = new Path2D.Double();
        for (int i = 0; i < pts.length; i++) {
            double px = cx + pts[i][0] * cos - pts[i][1] * sin;
            double py = cy + pts[i][0] * sin + pts[i][1] * cos;
            if (i == 0) {
                p.moveTo(px, py);
            } else {
                p.lineTo(px, py);
            }
        }
        p.closePath();
        g.setColor(col);
        g.fill(p);
    }

    // The C wind cell in each state, at the size of a half-width cell on the 9-cell page, night and day.
    static void windLegend(File f) throws Exception {
        String[] titles = {"逆風・弱 ▶", "逆風・強 ➤", "順風・弱 ▶", "側風・強 ➤", "還沒出發（北朝上）", "無風", "沒有天氣資料"};
        String[] notes = {"風速 14，從右前方來", "風速 28，從左前方來", "風速 10，從右後方來", "風速 24，從右邊來",
                          "風速 21，從西南西來", "風速不到 1", ""};
        String[] nums = {"12", "26", "9", "24", "21", "", "n/a"};
        int[] modes = {0, 0, 0, 0, 1, 2, 3};
        double[] flows = {30 + 180, -20 + 180, 160 + 180, 80 + 180, 240 + 180, 0, 0};
        boolean[] strong = {false, true, false, true, true, false, false};
        Color[] cols = {HEAD, HEAD, TAIL, CROSS, null, null, null};
        int cw = 141, ch = 85;
        double sc = 2.0;
        int pw = (int) (cw * sc), ph = (int) (ch * sc), gap = 30, capH = 64, top = 70, rowHead = 44;
        int sheetW = gap + titles.length * (pw + gap), sheetH = top + 2 * (rowHead + capH + ph + gap);
        BufferedImage img = new BufferedImage(sheetW, sheetH, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        hints(g);
        g.setColor(new Color(0xF4F4F4));
        g.fillRect(0, 0, sheetW, sheetH);
        g.setColor(Color.BLACK);
        g.setFont(cjk.deriveFont(Font.BOLD, 30f));
        g.drawString("C 版風格子：▶ 弱風（不到 20 km/h）　➤ 強風（20 km/h 以上）　箭頭指向風吹去的方向，前進方向朝上", gap, 46);
        for (int row = 0; row < 2; row++) {
            boolean day = row == 1;
            int y0 = top + row * (rowHead + capH + ph + gap);
            g.setColor(new Color(0x333333));
            g.setFont(cjk.deriveFont(Font.BOLD, 24f));
            g.drawString(day ? "白天" : "夜間", gap, y0 + 30);
            for (int i = 0; i < titles.length; i++) {
                int x0 = gap + i * (pw + gap);
                g.setColor(Color.BLACK);
                g.setFont(cjk.deriveFont(Font.BOLD, 21f));
                g.drawString(titles[i], x0, y0 + rowHead + 24);
                g.setColor(new Color(0x555555));
                g.setFont(cjk.deriveFont(Font.PLAIN, 18f));
                g.drawString(notes[i], x0, y0 + rowHead + 50);
                BufferedImage cell = new BufferedImage(pw, ph, BufferedImage.TYPE_INT_RGB);
                Graphics2D cg = cell.createGraphics();
                hints(cg);
                cg.scale(sc, sc);
                curKind = 3;
                fg = day ? Color.BLACK : Color.WHITE;
                bg = day ? Color.WHITE : Color.BLACK;
                cg.setColor(bg);
                cg.fillRect(0, 0, cw, ch);
                Font lf = dejavuAt("medium");
                windArrowCell(cg, new int[]{0, 0, cw, ch}, "WIND KPH", nums[i], lf, fg, modes[i], flows[i], strong[i],
                              cols[i] == null ? fg : cols[i]);
                cg.dispose();
                g.drawImage(cell, x0, y0 + rowHead + capH, null);
                g.setColor(new Color(0x999999));
                g.drawRect(x0 - 1, y0 + rowHead + capH - 1, pw + 1, ph + 1);
            }
        }
        g.dispose();
        ImageIO.write(img, "png", f);
        System.out.println("wrote " + f.getName() + " " + sheetW + "x" + sheetH);
    }

    static int smallH(int cw, int maxH) {
        return curKind == 3 ? fitHeight("888.8", cw, maxH, 95) : fitHeight("888", cw, maxH, 85);
    }
    static int innerWidth(int cw) { return cw - 2 * sideMargin(cw); }
    static int heightForWidth(String t, int maxW) { int u = units(t); return u > 0 ? maxW * CAP / u : 0; }

    static int fitHeight(String tpl, int cw, int freeH, int pct) {
        int h = freeH * pct / 100;
        int byWidth = heightForWidth(tpl, innerWidth(cw));
        return Math.min(byWidth, h);
    }

    static int fitTo(String t, int h, int maxW) { return width(t, h) <= maxW ? h : heightForWidth(t, maxW); }

    static void drawDigits(Graphics2D g, double x, double y, String text, int h, Color fg, Color bg) {
        double s = (double) h / CAP, ox = x;
        for (char ch : text.toCharArray()) {
            int gi = CHARS.indexOf(ch);
            if (gi < 0) {
                continue;
            }
            if (gi == 10) {
                s = s * 60 / 100;
                continue;
            }
            fill(g, OUTER.get(gi), ox, y, s, fg);
            fill(g, HOLES.get(gi), ox, y, s, bg);
            ox += ADV[gi] * s;
        }
    }

    static void fill(Graphics2D g, List<int[]> contours, double ox, double oy, double s, Color c) {
        g.setColor(c);
        for (int[] xy : contours) {
            Path2D p = new Path2D.Double();
            for (int k = 0; k < xy.length / 2; k++) {
                double px = ox + xy[2 * k] * s, py = oy + xy[2 * k + 1] * s;
                if (k == 0) {
                    p.moveTo(px, py);
                } else {
                    p.lineTo(px, py);
                }
            }
            p.closePath();
            g.fill(p);
        }
    }
}
