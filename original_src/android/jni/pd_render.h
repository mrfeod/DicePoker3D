#pragma once
//*******************************//
#include "w_Font.h"

//It's magic for Cyryllic sym
#define bp 53266 //before cyryllic p
#define ap 53458 //after cyryllic p
//*******************************//
//#include "importgl.h" 
//*******************************//
namespace pd_render
{
    extern w_Font *fontBig, *fontMiddle, *fontSmall, *fontMenu;
    extern GLuint cube_texture[2], table_texture[1], wax_texture[1], flame_texture[75], coin_texture[1];
    extern GLint TextureFilterMIN,TextureFilterMAG,g_nMaxAnisotropy;
    extern int flame;

//*******************************//
    void ShadowMatrix(GLfloat matrix[4][4], GLfloat plane[4], GLfloat lightpos[4]);
    GLuint LoadTexture(const char *FileName, GLint WrapMode);
    void RenderFrame();
}
