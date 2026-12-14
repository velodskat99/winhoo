import Toybox.Graphics;
import Toybox.Lang;

//! Measured once per layout. The north marker uses the same left edge as the drawn title.
class CellTitle {
    private var _right as Number;
    private var _text as String;
    private var _font as Graphics.FontDefinition;
    private var _bold as Boolean;
    var left as Number;

    function initialize(dc as Graphics.Dc, cell as Array<Number>, idx as Number, title as String, brief as String) {
        _right = ZoomLayout.labelRight(cell[0], cell[2]);
        _bold = idx != 0;
        var extra = _bold ? 1 : 0;
        var available = BigDigits.innerWidth(cell[2]) - extra;
        _font = ZoomLayout.LABEL_FONTS[idx];
        _text = title;
        var width = dc.getTextWidthInPixels(title, _font);
        if (width > available) {
            _text = brief;
            width = dc.getTextWidthInPixels(brief, _font);
            while (width > available && idx + 1 < ZoomLayout.LABEL_FONTS.size()) {
                idx++;
                _font = ZoomLayout.LABEL_FONTS[idx];
                width = dc.getTextWidthInPixels(brief, _font);
            }
        }
        left = _right - width - extra;
    }

    function draw(dc as Graphics.Dc, y as Number) as Void {
        dc.drawText(_right, y, _font, _text, Graphics.TEXT_JUSTIFY_RIGHT);
        if (_bold) {
            dc.drawText(_right - 1, y, _font, _text, Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }
}
