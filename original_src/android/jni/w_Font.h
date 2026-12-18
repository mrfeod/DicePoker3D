#include <ft2build.h>
#include FT_FREETYPE_H
#include "importgl.h"

#define GL_CLAMP_TO_EDGE			0x812F

struct sym_texture
{
    uint32_t texture;
    int GlyphWidth;
    int GlyphHeight;
    int TextureWidth;
    int TextureHeight;
    int Shift;
};

class w_Font
{
    public:
    sym_texture textures_table [190];
    FT_Library  library;
    FT_Face     face;
    float GlyphInterval;
    float StringInterval;
	int FontSize;
    //FT_Bool     use_kerning;
    //FT_UInt     previous;
	/*
    GLfloat height();
    GLfloat ascender();
    GLfloat descender();
	*/
	int StringWidth(const char *str);
	int StringHeight(const char *str);
    int LoadFont(const char* filepathname, int size, float GlyphInt, float StringInt);
    void RenderGlyph(float X, float &x, float &y, char ch);
    void print(float x, float y, const char *str);
};
