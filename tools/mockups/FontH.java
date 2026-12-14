import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.File;
public class FontH {
    public static void main(String[] a) throws Exception {
        Font base = Font.createFont(Font.TRUETYPE_FONT, new File(a[0]));
        Graphics2D g = new BufferedImage(10, 10, BufferedImage.TYPE_INT_RGB).createGraphics();
        String[] names = {"xtiny", "tiny", "small", "medium", "large"};
        double[] pt = {5.492, 7.3227, 8.5431, 9.7635, 15.8658};
        for (int i = 0; i < pt.length; i++) {
            Font f = base.deriveFont((float) (pt[i] * 156 / 72.0));
            FontMetrics fm = g.getFontMetrics(f);
            System.out.printf("%-6s em %.1f px  ascent %d descent %d -> %d%n", names[i], pt[i] * 156 / 72.0, fm.getAscent(), fm.getDescent(), fm.getAscent() + fm.getDescent());
        }
    }
}
