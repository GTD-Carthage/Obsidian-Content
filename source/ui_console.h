//------------------------------------------------------------------------
//  Live build console
//------------------------------------------------------------------------

#pragma once

#include <string_view>

#include <FL/Fl_Double_Window.H>

class Fl_Text_Buffer;
class Fl_Text_Display;

class UI_Console : public Fl_Double_Window
{
  private:
    Fl_Text_Display *display;
    Fl_Text_Buffer *buffer;

  public:
    UI_Console(int W, int H, const char *title);
    virtual ~UI_Console();

    void Append(std::string_view text);
    void BeginBuild();

  private:
    static void log_display(std::string_view text, void *priv_data);
    static void clear_callback(Fl_Widget *widget, void *priv_data);
    static void close_callback(Fl_Widget *widget, void *priv_data);
};

