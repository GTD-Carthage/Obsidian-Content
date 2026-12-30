//------------------------------------------------------------------------
//  Live build console
//------------------------------------------------------------------------

#include "ui_console.h"

#include <algorithm>
#include <string>

#include <FL/Fl_Button.H>
#include <FL/Fl_Text_Buffer.H>
#include <FL/Fl_Text_Display.H>

#include "main.h"
#include "m_trans.h"
#include "sys_debug.h"

namespace
{
constexpr int MAX_CONSOLE_CHARS = 1000000;
}

UI_Console::UI_Console(int W, int H, const char *title)
    : Fl_Double_Window(W, H, title), display(nullptr), buffer(new Fl_Text_Buffer)
{
    box(FL_NO_BOX);
    size_range(KromulentWidth(500), KromulentHeight(260));
    callback(close_callback, this);

    const int pad = KromulentWidth(8);
    const int footer_h = KromulentHeight(42);

    display = new Fl_Text_Display(pad, pad, W - pad * 2, H - footer_h - pad * 2);
    display->buffer(buffer);
    display->color(WINDOW_BG);
    display->textcolor(FONT_COLOR);
    display->textfont(FL_COURIER);
    display->textsize(small_font_size);
    display->wrap_mode(Fl_Text_Display::WRAP_AT_BOUNDS, 0);
    display->scrollbar_width(KromulentWidth(14));

    auto *clear = new Fl_Button(W - pad - KromulentWidth(84), H - footer_h + KromulentHeight(6),
                                KromulentWidth(84), KromulentHeight(30), _("Clear"));
    clear->box(button_style);
    clear->color(BUTTON_COLOR);
    clear->labelcolor(FONT2_COLOR);
    clear->labelfont(font_style);
    clear->callback(clear_callback, this);

    resizable(display);
    end();

    LogSetLiveDisplay(log_display, this);
}

UI_Console::~UI_Console()
{
    LogSetLiveDisplay(nullptr, nullptr);
    if (display) display->buffer(nullptr);
    delete buffer;
}

void UI_Console::Append(std::string_view text)
{
    if (text.empty()) return;

    const std::string copy(text);
    buffer->append(copy.c_str());
    const int length = buffer->length();
    if (length > MAX_CONSOLE_CHARS)
    {
        int remove_to = length - MAX_CONSOLE_CHARS;
        while (remove_to < length && buffer->byte_at(remove_to) != '\n')
        {
            ++remove_to;
        }
        buffer->remove(0, std::min(remove_to + 1, length));
    }

    display->scroll(buffer->count_lines(0, buffer->length()) + 1, 0);
    display->redraw();
}

void UI_Console::BeginBuild()
{
    buffer->text("");
    Append("Build console ready.\n");
    show();
    take_focus();
}

void UI_Console::log_display(std::string_view text, void *priv_data)
{
    static_cast<UI_Console *>(priv_data)->Append(text);
}

void UI_Console::clear_callback(Fl_Widget *, void *priv_data)
{
    auto *console = static_cast<UI_Console *>(priv_data);
    console->buffer->text("");
}

void UI_Console::close_callback(Fl_Widget *, void *priv_data)
{
    static_cast<UI_Console *>(priv_data)->hide();
}

