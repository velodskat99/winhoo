import java.awt.*;
import java.awt.image.BufferedImage;
import javax.imageio.ImageIO;
import java.io.File;

public class GlyphRef {
    public static void main(String[] a) throws Exception {
        String[] fonts = {"Apple Symbols", "Zapf Dingbats", "Hiragino Sans", "PingFang TC", "Menlo", "Arial Unicode MS"};
        BufferedImage img = new BufferedImage(900, 130 * fonts.length, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setColor(Color.WHITE);
        g.fillRect(0, 0, 900, 130 * fonts.length);
        for (int i = 0; i < fonts.length; i++) {
            Font f = new Font(fonts[i], Font.PLAIN, 96);
            g.setColor(Color.GRAY);
            g.setFont(new Font("SansSerif", Font.PLAIN, 18));
            g.drawString(fonts[i] + (f.getFamily().equals(fonts[i]) ? "" : " (fallback " + f.getFamily() + ")"), 10, 130 * i + 24);
            g.setColor(Color.BLACK);
            g.setFont(f);
            g.drawString("▶  ➤", 300, 130 * i + 110);
        }
        ImageIO.write(img, "png", new File(a[0]));
    }
}
