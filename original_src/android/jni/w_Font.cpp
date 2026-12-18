#include "w_Font.h"
//#include <stdio.h>

int NextP2(int Val)
{
    int RVal = 2;

    while(RVal < Val) RVal <<= 1;

    return RVal;
}
/*
GLfloat w_Font::height() {
	return (GLfloat)(face->size->metrics.height >> 6);
}

GLfloat w_Font::ascender() {
	return (GLfloat)(face->size->metrics.ascender >> 6);
}

GLfloat w_Font::descender() {
	return (GLfloat)(face->size->metrics.descender >> 6);
}
*/

int w_Font::StringWidth(const char *str)
{
	int Width = 0;
	int result = 0;
    for (int len = 0; str[len]!='\0';len++)
	{	
		while(str[len]!='\n' && str[len]!='\0')
		{
			if(str[len] == ' ')
				Width += GlyphInterval*0.5*textures_table['N'].GlyphWidth;
			else 
				Width += textures_table[str[len]].GlyphWidth + GlyphInterval*0.1*textures_table['N'].GlyphWidth;
			len++;
		}
		if(result < Width) 	result = Width;
		Width = 0;
	}
	return result;
}

int w_Font::StringHeight(const char *str)
{
	int Height = StringInterval*1.5*textures_table['N'].GlyphHeight;
    for (int len = 0; str[len]!='\0'; len++)
	{	
		if(str[len]=='\n')
			Height += StringInterval*1.5*textures_table['N'].GlyphHeight;
	}
	return Height;
}

int w_Font::LoadFont(const char* filepathname, int size, float GlyphInt, float StringInt)
{
    GlyphInterval = GlyphInt;
    StringInterval = StringInt;
    FontSize = size;

    FT_Error error;
	
    error = FT_Init_FreeType( &library );

    error = FT_New_Face( library, filepathname, 0, &face );
    error == FT_Err_Unknown_File_Format;

    if( FT_Set_Pixel_Sizes( face, 0, size ) != 0)
        return false;

    FT_UInt glyph_index;
    FT_Bitmap bitmap;
    int BitmapWidth;
    int BitmapHeight;
    int TextureWidth;
    int TextureHeight;
    GLubyte * TextureBuffer;

    //use_kerning = FT_HAS_KERNING( face );

    for(wchar_t ch = 0; ch <= 1103; ch++)
    {
        glyph_index = FT_Get_Char_Index( face, ch );

        error = FT_Load_Glyph(face, glyph_index, FT_LOAD_RENDER );

        bitmap = face->glyph->bitmap;

        BitmapWidth = face->glyph->bitmap.width;
        BitmapHeight = face->glyph->bitmap.rows;

        TextureWidth = NextP2(BitmapWidth);
        TextureHeight= NextP2(BitmapHeight);

        TextureBuffer = new GLubyte[ TextureWidth * TextureHeight ];

        for(int j = 0; j < TextureHeight; ++j)
        {
            for(int i = 0; i < TextureWidth; ++i)
            {
                TextureBuffer[ j*TextureWidth + i ] = (j >= BitmapHeight || i >= BitmapWidth ? 0 : bitmap.buffer[ j*BitmapWidth + i ]);
            }
        }

        glEnable(GL_TEXTURE_2D);

        if(ch <= 126)
        {
            //textures_table[ch].Shift = face->glyph->advance.x >> 6;
            textures_table[ch].TextureWidth = TextureWidth;
            textures_table[ch].TextureHeight = TextureHeight;
            textures_table[ch].GlyphWidth = BitmapWidth;
            textures_table[ch].GlyphHeight = BitmapHeight;
            glGenTextures(1, &textures_table[ch].texture);
            glBindTexture(GL_TEXTURE_2D, textures_table[ch].texture);
        }
        else
        {
            //textures_table[ch-914].Shift = face->glyph->advance.x >> 6;
            textures_table[ch-914].TextureWidth = TextureWidth;
            textures_table[ch-914].TextureHeight = TextureHeight;
            textures_table[ch-914].GlyphWidth = BitmapWidth;
            textures_table[ch-914].GlyphHeight = BitmapHeight;
            glGenTextures(1, &textures_table[ch-914].texture);
            glBindTexture(GL_TEXTURE_2D, textures_table[ch-914].texture);
        }

        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

        glTexEnvf(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);

        glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, TextureWidth, TextureHeight, 0, GL_ALPHA, GL_UNSIGNED_BYTE, TextureBuffer);
        glBindTexture(GL_TEXTURE_2D, 0);
        glDisable(GL_TEXTURE_2D);

        if(ch == 126) ch += 913;
    }
			
    return error;
}

void w_Font::RenderGlyph(float X, float &x, float &y, char ch) 
{
	glLoadIdentity();
    switch (ch)
    {
        case ' ':
            x += GlyphInterval*0.5*textures_table['N'].GlyphWidth;
            break;

        case '\n':
            x = X;
            y += StringInterval*1.5*textures_table['N'].GlyphHeight;
            break;

        default:
        {
            glLoadIdentity();
            //Numbers
            if( ch >= '1' && ch <= '9' && ch != '6' && ch != '8')
                glTranslatef(0, textures_table['6'].GlyphHeight-textures_table['1'].GlyphHeight, 0 );
            if( ch == '0')
                glTranslatef(0, textures_table['0'].GlyphHeight-textures_table['1'].GlyphHeight, 0 );
            //Latin
            if( ch >= 'a' && ch <= 'z' && ch != 'b' && ch != 'd' && ch != 'l' && ch != 't' && ch != 'h' && ch != 'f' && ch != 'i' && ch != 'j' && ch != 'k')
                glTranslatef(0, textures_table['N'].GlyphHeight-textures_table['n'].GlyphHeight, 0 );
            if( ch == 'i' || ch == 'l' || ch == 'h')
                glTranslatef(0, textures_table['k'].GlyphHeight-textures_table['i'].GlyphHeight, 0 );
            //Cyrillic: б, ф, й
            if( ch >= 1072-914 && ch <= 1103-914 && ch != 1073-914 && ch != 1074-914 && ch != 1092-914 && ch != 1081-914)
                glTranslatef(0, textures_table['N'].GlyphHeight-textures_table['n'].GlyphHeight, 0 );
            //Cyrillic: Й
            if( ch == 1049-914)
                glTranslatef(0, textures_table[134].GlyphHeight-textures_table[135].GlyphHeight, 0 );
            //Symbols
            if( ch == '\\' || ch == '#' || ch == '%' || ch == '(' || ch == ')' || ch == '+' || ch == '-' || ch == '/' || ch == '[' || ch == ']' || ch == '$' || (ch >= '<' && ch <= '>') )
                glTranslatef(0, (textures_table['N'].GlyphHeight-textures_table[ch].GlyphHeight)/2.0, 0 );
            if( ch == '@' || ch == '&' || ch == '.' || ch == ':' || ch == '_')
                glTranslatef(0, textures_table['N'].GlyphHeight-textures_table[ch].GlyphHeight, 0 );
            if( ch == ',' )
                glTranslatef(0, textures_table['N'].GlyphHeight-textures_table['.'].GlyphHeight, 0 );
            if( ch == ';' )
                glTranslatef(0, textures_table['N'].GlyphHeight-textures_table[':'].GlyphHeight, 0 );
					
            //if(ch > 126) ch -= 69;
            float vertices[] = {
                x,y,
                x+textures_table[ch].TextureWidth,y,
                x,y+textures_table[ch].TextureHeight,
                x,y+textures_table[ch].TextureHeight,
                x+textures_table[ch].TextureWidth,y,
                x+textures_table[ch].TextureWidth,y+textures_table[ch].TextureHeight,
            };

            const float triangleTexCoords [] =
            {
                0,0,1,0,0,1,0,1,1,0,1,1
            };
			
			glEnable(GL_BLEND);
			
            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,textures_table[ch].texture);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords);
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);

            glVertexPointer(2, GL_FLOAT, 0, vertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glDrawArrays(GL_TRIANGLES, 0, 6);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
			glDisable(GL_BLEND);
            /*
            FT_UInt glyph_index = FT_Get_Char_Index( face, ch );

            if ( use_kerning && previous && glyph_index )
            {
                FT_Vector  delta;

                FT_Get_Kerning( face, previous, glyph_index,
                              FT_KERNING_DEFAULT, &delta );

                x += delta.x >> 6;
            }

            previous = glyph_index;

            x += textures_table[ch].Shift;
            */

            x += textures_table[ch].GlyphWidth + GlyphInterval*0.1*textures_table['N'].GlyphWidth;
        }
    }

}

void w_Font::print(float x, float y, const char *str)
{
    float X = x;
	//uint32_t text[256];
	
	//FILE* f = fopen("/sdcard/file.txt", "a+");
	
    //size_t len = 0;
	//while(str[len]!='\0')
	//{
		//text[len] = (uint32_t)str[len];
		
		//fprintf(f, "%d=%c  ", str[len], str[len]);
		
	//	len++;
	//}
	//text[len] = '\0';
	//fprintf(f, "\n");
	//fclose(f);
	
	
    for (int len = 0; str[len]!='\0'; len++)
	{	
        RenderGlyph(X, x, y, str[len]);
		//fprintf(f, "%d=%c  ", str[len], str[len]);
	}
	//fprintf(f, "\n");
	//fclose(f);
}
