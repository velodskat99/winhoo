import java.awt.*;
import java.awt.geom.Path2D;
import java.awt.image.BufferedImage;
import javax.imageio.ImageIO;
import java.io.File;

public class AngleStrip {
    // rows: weak (isosceles B/L 0.86), strong (notched dart B/L 0.72, notch 30 %)
    static final double[][][] ROWS = {
        {{0, -1}, {0.566, 0.825}, {-0.566, 0.825}},                 // weak, B/L 0.62
        {{0, -1}, {0.638, 0.771}, {-0.638, 0.771}},                 // weak, B/L 0.72
        {{0, -1}, {0.720, 0.694}, {0, 0.101}, {-0.720, 0.694}},     // strong, B/L 0.85, notch 35 %
        {{0, -1}, {0.638, 0.771}, {0, 0.240}, {-0.638, 0.771}}};    // strong, B/L 0.72, notch 30 %

    public static void main(String[] a) throws Exception {
        int cell = 90, n = 8;
        BufferedImage img = new BufferedImage(cell * n + 20, cell * 4 + 20, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setColor(Color.BLACK);
        g.fillRect(0, 0, img.getWidth(), img.getHeight());
        for (int row = 0; row < 4; row++) {
            for (int i = 0; i < n; i++) {
                double deg = i * 45 + 20;
                double cx = 10 + cell * i + cell / 2.0, cy = 10 + cell * row + cell / 2.0, r = 27;
                g.setColor(new Color(0x333333));
                g.drawOval((int) (cx - r), (int) (cy - r), (int) (2 * r), (int) (2 * r));
                double[][] pts = ROWS[row];
                double t = Math.toRadians(deg), cos = Math.cos(t), sin = Math.sin(t);
                Path2D p = new Path2D.Double();
                for (int k = 0; k < pts.length; k++) {
                    double px = cx + r * (pts[k][0] * cos - pts[k][1] * sin);
                    double py = cy + r * (pts[k][0] * sin + pts[k][1] * cos);
                    if (k == 0) p.moveTo(px, py); else p.lineTo(px, py);
                }
                p.closePath();
                g.setColor(row < 2 ? new Color(0xEF9F27) : new Color(0x378ADD));
                g.fill(p);
                // small tick showing the intended direction, outside the circle
                g.setColor(Color.WHITE);
                g.fillOval((int) (cx + (r + 6) * Math.sin(t)) - 2, (int) (cy - (r + 6) * Math.cos(t)) - 2, 4, 4);
            }
        }
        ImageIO.write(img, "png", new File(a[0]));
    }
}
