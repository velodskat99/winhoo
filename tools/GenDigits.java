import java.awt.Font;
import java.awt.Shape;
import java.awt.font.FontRenderContext;
import java.awt.font.GlyphVector;
import java.awt.geom.PathIterator;
import java.io.File;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * Generates zoompage/source/DigitGlyphs.mc: the outlines of "0123456789.:-/na%" from a TrueType font,
 * for Zoom Page's large digits (BigDigits.mc).
 *
 * - Scaled so the top of the digits is y = 0 and the baseline y = CAP (default 250); x uses the same scale.
 * - A non-digit glyph that would fall outside 0..255 (a '/' below the baseline, say) is scaled uniformly
 *   (x about its horizontal centre) and shifted so its box spans exactly 0..CAP; the advance is kept.
 *   Any point still outside 0..255 is an error (use a lower CAP).
 * - Flattened, then simplified with Douglas-Peucker to at most 60 points per contour
 *   (Dc.fillPolygon takes at most 64).
 * - Split into outer contours and holes by signed area; stored as ByteArrays (0-255).
 * - Digits are made tabular (each centred in the widest digit's advance).
 *
 * Run from the project root (Java 11+, no build step):
 *   java -Djava.awt.headless=true tools/GenDigits.java tools/fonts/BarlowCondensed-Bold.ttf \
 *     zoompage/source/DigitGlyphs.mc [cap height]
 */
public class GenDigits {
    static final String CHARS = "0123456789.:-/na%";
    static double CAP = 250.0;
    static final int MAX_POINTS = 60;
    static final double FONT_SIZE = 1000.0;
    static final double FLATNESS = 0.25;      // font units at FONT_SIZE
    static final double START_EPSILON = 0.6;  // normalised units (cap height = 250)

    public static void main(String[] args) throws Exception {
        if (args.length < 2 || args.length > 3) {
            System.err.println("usage: java tools/GenDigits.java <font.ttf> <out.mc> [cap height]");
            System.exit(2);
        }
        if (args.length == 3) {
            CAP = Double.parseDouble(args[2]);
        }
        Font font = Font.createFont(Font.TRUETYPE_FONT, new File(args[0])).deriveFont((float) FONT_SIZE);
        FontRenderContext frc = new FontRenderContext(null, true, true);

        List<List<List<double[]>>> raw = new ArrayList<>();
        double[] advances = new double[CHARS.length()];
        double top = 0;
        for (int i = 0; i < CHARS.length(); i++) {
            char c = CHARS.charAt(i);
            GlyphVector gv = font.createGlyphVector(frc, String.valueOf(c));
            Shape outline = gv.getGlyphOutline(0);
            advances[i] = gv.getGlyphMetrics(0).getAdvance();
            raw.add(contours(outline));
            if (Character.isDigit(c)) {
                top = Math.min(top, outline.getBounds2D().getMinY());
            }
        }
        double scale = CAP / -top;

        // Tabular digits: centre each digit in the widest digit's advance, so a changing number keeps
        // its width (many fonts have a narrow "1" by default).
        double[] shift = new double[CHARS.length()];
        double widest = 0;
        for (int i = 0; i < 10; i++) {
            widest = Math.max(widest, advances[i]);
        }
        for (int i = 0; i < 10; i++) {
            shift[i] = (widest - advances[i]) / 2;
            advances[i] = widest;
        }

        StringBuilder outer = new StringBuilder();
        StringBuilder holes = new StringBuilder();
        StringBuilder adv = new StringBuilder();
        int maxPts = 0;
        for (int i = 0; i < CHARS.length(); i++) {
            List<int[]> polys = new ArrayList<>();
            List<Double> areas = new ArrayList<>();
            List<List<double[]>> normed = new ArrayList<>();
            for (List<double[]> contour : raw.get(i)) {
                List<double[]> norm = new ArrayList<>();
                for (double[] p : contour) {
                    norm.add(new double[] { (p[0] + shift[i]) * scale, (p[1] - top) * scale });
                }
                normed.add(norm);
            }
            if (!Character.isDigit(CHARS.charAt(i))) {
                fitIntoRange(normed, CHARS.charAt(i));
            }
            for (List<double[]> norm : normed) {
                List<double[]> simple = fitPoints(norm);
                int[] packed = pack(simple);
                for (double[] p : simple) {
                    if (Math.round(p[0]) < 0 || Math.round(p[0]) > 255 || Math.round(p[1]) < 0 || Math.round(p[1]) > 255) {
                        System.err.println("glyph '" + CHARS.charAt(i) + "' has a point outside 0..255 (" + p[0] + ", "
                                + p[1] + "): use a lower cap height");
                        System.exit(1);
                    }
                }
                if (packed.length >= 6) {
                    polys.add(packed);
                    areas.add(signedArea(packed));
                    maxPts = Math.max(maxPts, packed.length / 2);
                }
            }
            int biggest = 0;
            for (int k = 1; k < areas.size(); k++) {
                if (Math.abs(areas.get(k)) > Math.abs(areas.get(biggest))) {
                    biggest = k;
                }
            }
            double outerSign = Math.signum(areas.get(biggest));
            List<String> o = new ArrayList<>();
            List<String> h = new ArrayList<>();
            for (int k = 0; k < polys.size(); k++) {
                String lit = byteArray(polys.get(k));
                if (Math.signum(areas.get(k)) == outerSign) {
                    o.add(lit);
                } else {
                    h.add(lit);
                }
            }
            String label = "'" + CHARS.charAt(i) + "'";
            outer.append("        [").append(String.join(",\n         ", o)).append("], // ").append(label).append('\n');
            holes.append("        [").append(String.join(",\n         ", h)).append("], // ").append(label).append('\n');
            adv.append(i == 0 ? "" : ", ").append(Math.round(advances[i] * scale));
            System.out.printf("%s contours=%d outer=%d holes=%d advance=%d%n", label, polys.size(), o.size(), h.size(),
                    Math.round(advances[i] * scale));
        }

        try (PrintWriter w = new PrintWriter(new File(args[1]), StandardCharsets.UTF_8)) {
            w.println("// Generated by tools/GenDigits.java from " + new File(args[0]).getName() + " - do not edit by hand.");
            w.println("// Font: " + font.getFontName() + " (licence and attribution: README.md).");
            w.println("import Toybox.Lang;");
            w.println();
            w.println("//! Outlines of \"" + CHARS + "\": digit top at y = 0, baseline at y = CAP, x on the same scale.");
            w.println("//! Each contour is a ByteArray of x, y pairs (at most " + MAX_POINTS + " points).");
            w.println("module DigitGlyphs {");
            w.println("    const CHARS = \"" + CHARS + "\";");
            w.println("    const CAP = " + (int) CAP + ";");
            w.println("    const MAX_POINTS = " + MAX_POINTS + ";");
            w.println("    //! Advance width per glyph, in the same units.");
            w.println("    const ADVANCE = [" + adv + "] as Array<Number>;");
            w.println("    //! Filled with the digit colour.");
            w.println("    const OUTER = [");
            w.print(outer);
            w.println("    ] as Array<Array<ByteArray>>;");
            w.println("    //! Counters (the holes in 0, 4, 6, 8, 9), filled with the cell background.");
            w.println("    const HOLES = [");
            w.print(holes);
            w.println("    ] as Array<Array<ByteArray>>;");
            w.println("}");
        }
        System.out.println("max points per contour: " + maxPts + ", scale " + scale);
    }

    /** Scales and shifts a glyph that leaves 0..255 so its box spans 0..CAP; leaves others alone. */
    static void fitIntoRange(List<List<double[]>> cs, char c) {
        double minX = Double.MAX_VALUE, maxX = -Double.MAX_VALUE, minY = Double.MAX_VALUE, maxY = -Double.MAX_VALUE;
        for (List<double[]> contour : cs) {
            for (double[] p : contour) {
                minX = Math.min(minX, p[0]);
                maxX = Math.max(maxX, p[0]);
                minY = Math.min(minY, p[1]);
                maxY = Math.max(maxY, p[1]);
            }
        }
        if (Math.round(minX) >= 0 && Math.round(maxX) <= 255 && Math.round(minY) >= 0 && Math.round(maxY) <= 255) {
            return;
        }
        double k = CAP / (maxY - minY);
        double cx = (minX + maxX) / 2;
        System.out.printf("fitted '%c': box x %.1f..%.1f, y %.1f..%.1f -> scale %.3f, y 0..%d%n", c, minX, maxX, minY,
                maxY, k, (int) CAP);
        for (List<double[]> contour : cs) {
            for (double[] p : contour) {
                p[0] = cx + (p[0] - cx) * k;
                p[1] = (p[1] - minY) * k;
            }
        }
    }

    static List<List<double[]>> contours(Shape s) {
        List<List<double[]>> out = new ArrayList<>();
        List<double[]> cur = null;
        double[] seg = new double[6];
        for (PathIterator it = s.getPathIterator(null, FLATNESS); !it.isDone(); it.next()) {
            int type = it.currentSegment(seg);
            if (type == PathIterator.SEG_MOVETO) {
                if (cur != null && cur.size() > 2) {
                    out.add(cur);
                }
                cur = new ArrayList<>();
                cur.add(new double[] { seg[0], seg[1] });
            } else if (type == PathIterator.SEG_LINETO && cur != null) {
                cur.add(new double[] { seg[0], seg[1] });
            } else if (type == PathIterator.SEG_CLOSE) {
                if (cur != null && cur.size() > 2) {
                    out.add(cur);
                }
                cur = null;
            }
        }
        if (cur != null && cur.size() > 2) {
            out.add(cur);
        }
        return out;
    }

    /** Raises the Douglas-Peucker tolerance until the closed contour has at most MAX_POINTS points. */
    static List<double[]> fitPoints(List<double[]> pts) {
        double eps = START_EPSILON;
        List<double[]> simple = simplifyClosed(pts, eps);
        while (pack(simple).length / 2 > MAX_POINTS) {
            eps *= 1.2;
            simple = simplifyClosed(pts, eps);
        }
        return simple;
    }

    static List<double[]> simplifyClosed(List<double[]> pts, double eps) {
        List<double[]> p = new ArrayList<>(pts);
        if (p.size() > 1 && dist(p.get(0), p.get(p.size() - 1)) < 1e-9) {
            p.remove(p.size() - 1);
        }
        int n = p.size();
        if (n <= 3) {
            return p;
        }
        int far = 1;
        for (int i = 2; i < n; i++) {
            if (dist(p.get(0), p.get(i)) > dist(p.get(0), p.get(far))) {
                far = i;
            }
        }
        List<double[]> a = dp(new ArrayList<>(p.subList(0, far + 1)), eps);
        List<double[]> bIn = new ArrayList<>(p.subList(far, n));
        bIn.add(p.get(0));
        List<double[]> b = dp(bIn, eps);
        List<double[]> out = new ArrayList<>(a);
        out.addAll(b.subList(1, b.size() - 1));
        return out;
    }

    static List<double[]> dp(List<double[]> pts, double eps) {
        if (pts.size() < 3) {
            return pts;
        }
        double[] s = pts.get(0);
        double[] e = pts.get(pts.size() - 1);
        int idx = 0;
        double max = -1;
        for (int i = 1; i < pts.size() - 1; i++) {
            double d = segmentDistance(pts.get(i), s, e);
            if (d > max) {
                max = d;
                idx = i;
            }
        }
        List<double[]> out = new ArrayList<>();
        if (max > eps) {
            List<double[]> left = dp(new ArrayList<>(pts.subList(0, idx + 1)), eps);
            List<double[]> right = dp(new ArrayList<>(pts.subList(idx, pts.size())), eps);
            out.addAll(left.subList(0, left.size() - 1));
            out.addAll(right);
        } else {
            out.add(s);
            out.add(e);
        }
        return out;
    }

    static double segmentDistance(double[] p, double[] a, double[] b) {
        double dx = b[0] - a[0];
        double dy = b[1] - a[1];
        double len2 = dx * dx + dy * dy;
        if (len2 == 0) {
            return dist(p, a);
        }
        double t = Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / len2));
        return dist(p, new double[] { a[0] + t * dx, a[1] + t * dy });
    }

    static double dist(double[] a, double[] b) {
        return Math.hypot(a[0] - b[0], a[1] - b[1]);
    }

    /** Rounds to whole units clamped to 0-255 and drops repeated points: x0, y0, x1, y1, ... */
    static int[] pack(List<double[]> pts) {
        List<Integer> out = new ArrayList<>();
        int lx = -1;
        int ly = -1;
        for (double[] p : pts) {
            int x = (int) Math.max(0, Math.min(255, Math.round(p[0])));
            int y = (int) Math.max(0, Math.min(255, Math.round(p[1])));
            if (x != lx || y != ly) {
                out.add(x);
                out.add(y);
                lx = x;
                ly = y;
            }
        }
        if (out.size() >= 4 && out.get(0).equals(out.get(out.size() - 2)) && out.get(1).equals(out.get(out.size() - 1))) {
            out.remove(out.size() - 1);
            out.remove(out.size() - 1);
        }
        int[] arr = new int[out.size()];
        for (int i = 0; i < arr.length; i++) {
            arr[i] = out.get(i);
        }
        return arr;
    }

    static double signedArea(int[] xy) {
        double a = 0;
        int n = xy.length / 2;
        for (int i = 0; i < n; i++) {
            int j = (i + 1) % n;
            a += (double) xy[2 * i] * xy[2 * j + 1] - (double) xy[2 * j] * xy[2 * i + 1];
        }
        return a / 2;
    }

    static String byteArray(int[] xy) {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < xy.length; i++) {
            sb.append(i == 0 ? "" : ",").append(xy[i]);
        }
        return sb.append("]b").toString();
    }
}
