#pragma once
//*******************************//
#include "FreeType.h"
//*******************************//
namespace pd_render
{
    extern freetype::font_data fontBig, fontMiddle, fontSmall, fontMenu;
    extern GLuint cube_texture[2], table_texture[1], wax_texture[1], flame_texture[75], coin_texture[1], cursor_texture[1];
    extern GLint TextureFilterMIN,TextureFilterMAG,g_nMaxAnisotropy;
    extern float shadowmatrix[4][4];
    extern float lightPos[4];
    extern float planeNormal[4];
    extern float cam_x, cam_y, cam_z, look_x, look_y, look_z;
    extern int flame;

//*******************************//
    GLuint LoadTexture(const char *FileName, GLint WrapMode);
    void ShadowMatrix(GLfloat matrix[4][4], GLfloat plane[4], GLfloat lightpos[4]);
    void RenderFrame();
}
