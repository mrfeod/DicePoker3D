//#include <SDL/SDL.h>
#include "pd_physic.h"
#include "pd_main.h"
#include "pd_render.h"
#include "pd_interface.h"
#include "pd_logic.h"
#include "select.h"
#include "pd_models.h"


using namespace std;
using namespace pd_logic;
using namespace pd_main;
using namespace pd_physic;
using namespace pd_interface;
using namespace SelectLine;

static void gluPerspective(GLfloat fovy, GLfloat aspect,
                           GLfloat zNear, GLfloat zFar)
{
    GLfloat xmin, xmax, ymin, ymax;

    ymax = zNear * (GLfloat)tan(fovy * PI / 360);
    ymin = -ymax;
    xmin = ymin * aspect;
    xmax = ymax * aspect;

    glFrustumx((GLfixed)(xmin * 65536), (GLfixed)(xmax * 65536),
               (GLfixed)(ymin * 65536), (GLfixed)(ymax * 65536),
               (GLfixed)(zNear * 65536), (GLfixed)(zFar * 65536));
}

static void gluLookAt(GLfloat eyex, GLfloat eyey, GLfloat eyez,
	              GLfloat centerx, GLfloat centery, GLfloat centerz,
	              GLfloat upx, GLfloat upy, GLfloat upz)
{
    GLfloat m[16];
    GLfloat x[3], y[3], z[3];
    GLfloat mag;

    z[0] = eyex - centerx;
    z[1] = eyey - centery;
    z[2] = eyez - centerz;
    mag = (float)sqrt(z[0] * z[0] + z[1] * z[1] + z[2] * z[2]);
    if (mag) {
        z[0] /= mag;
        z[1] /= mag;
        z[2] /= mag;
    }

    y[0] = upx;
    y[1] = upy;
    y[2] = upz;

    x[0] = y[1] * z[2] - y[2] * z[1];
    x[1] = -y[0] * z[2] + y[2] * z[0];
    x[2] = y[0] * z[1] - y[1] * z[0];

    y[0] = z[1] * x[2] - z[2] * x[1];
    y[1] = -z[0] * x[2] + z[2] * x[0];
    y[2] = z[0] * x[1] - z[1] * x[0];

    mag = (float)sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]);
    if (mag) {
        x[0] /= mag;
        x[1] /= mag;
        x[2] /= mag;
    }

    mag = (float)sqrt(y[0] * y[0] + y[1] * y[1] + y[2] * y[2]);
    if (mag) {
        y[0] /= mag;
        y[1] /= mag;
        y[2] /= mag;
    }

#define M(row,col)  m[col*4+row]
    M(0, 0) = x[0];
    M(0, 1) = x[1];
    M(0, 2) = x[2];
    M(0, 3) = 0.0;
    M(1, 0) = y[0];
    M(1, 1) = y[1];
    M(1, 2) = y[2];
    M(1, 3) = 0.0;
    M(2, 0) = z[0];
    M(2, 1) = z[1];
    M(2, 2) = z[2];
    M(2, 3) = 0.0;
    M(3, 0) = 0.0;
    M(3, 1) = 0.0;
    M(3, 2) = 0.0;
    M(3, 3) = 1.0;
#undef M
    {
        int a;
        GLfixed fixedM[16];
        for (a = 0; a < 16; ++a)
            fixedM[a] = (GLfixed)(m[a] * 65536);
        glMultMatrixx(fixedM);
    }

    glTranslatex((GLfixed)(-eyex * 65536),
                 (GLfixed)(-eyey * 65536),
                 (GLfixed)(-eyez * 65536));
}

namespace pd_render
{
   
	w_Font *fontBig, *fontMiddle, *fontSmall, *fontMenu;
    GLuint cube_texture[2], table_texture[1], wax_texture[1], flame_texture[75], coin_texture[1], cursor_texture[1];
    GLint TextureFilterMIN,TextureFilterMAG,g_nMaxAnisotropy;

    int flame = 0;

    void ShadowMatrix(GLfloat matrix[4][4], GLfloat plane[4], GLfloat lightpos[4])
    {
      GLfloat dot;
      dot = plane[0] * lightpos[0] +
            plane[1] * lightpos[1] +
            plane[2] * lightpos[2] +
            plane[3] * lightpos[3];
      matrix[0][0] = dot - lightpos[0] * plane[0];
      matrix[1][0] = 0.f - lightpos[0] * plane[1];
      matrix[2][0] = 0.f - lightpos[0] * plane[2];
      matrix[3][0] = 0.f - lightpos[0] * plane[3];
      matrix[0][1] = 0.f - lightpos[1] * plane[0];
      matrix[1][1] = dot - lightpos[1] * plane[1];
      matrix[2][1] = 0.f - lightpos[1] * plane[2];
      matrix[3][1] = 0.f - lightpos[1] * plane[3];
      matrix[0][2] = 0.f - lightpos[2] * plane[0];
      matrix[1][2] = 0.f - lightpos[2] * plane[1];
      matrix[2][2] = dot - lightpos[2] * plane[2];
      matrix[3][2] = 0.f - lightpos[2] * plane[3];
      matrix[0][3] = 0.f - lightpos[3] * plane[0];
      matrix[1][3] = 0.f - lightpos[3] * plane[1];
      matrix[2][3] = 0.f - lightpos[3] * plane[2];
      matrix[3][3] = dot - lightpos[3] * plane[3];
    }
/*
    GLuint LoadTexture(const char *FileName, GLint WrapMode)
    {
        GLuint texture;
        GLenum texture_format;
        SDL_Surface *TextureImage;

        if ( ( TextureImage = SDL_LoadBMP( FileName) ) )
        {
            int nOfColors = TextureImage->format->BytesPerPixel;
            if (nOfColors == 4)
            {
                if (TextureImage->format->Rmask == 0x000000ff)
                    texture_format = GL_RGBA;
                else
                    texture_format = GL_BGRA;
            }
            else if (nOfColors == 3)
            {
                if (TextureImage->format->Rmask == 0x000000ff)
                    texture_format = GL_RGB;
                else
                    texture_format = GL_BGR;
            }
            else
            {
                cerr << "warning: the image is not truecolor..  this will probably break" << endl;
            }
            glGenTextures( 1, &texture );
            glBindTexture( GL_TEXTURE_2D, texture );
            //if(Anisotrophic)glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAX_ANISOTROPY_EXT,g_nMaxAnisotropy);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, TextureFilterMAG);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, TextureFilterMIN);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, WrapMode);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, WrapMode);
            if((TextureFilterMIN==GL_LINEAR)||(TextureFilterMIN==GL_NEAREST))glTexImage2D( GL_TEXTURE_2D, 0, nOfColors, TextureImage->w,TextureImage->h, 0, texture_format, GL_UNSIGNED_BYTE, TextureImage->pixels );
            else
                gluBuild2DMipmaps( GL_TEXTURE_2D, nOfColors, TextureImage->w,TextureImage->h, texture_format, GL_UNSIGNED_BYTE, TextureImage->pixels );
        }

        if ( TextureImage )
            //SDL_FreeSurface( TextureImage);
        return texture;
    }
*/
    void RenderDice(float length, float width, float height)
    {
        length /= 2;
        width /= 2;
        height /= 2;

        const float triangleVertices[] =
        {
            -length, -width,  height,
            length, -width,  height,
            length,  width,  height,
            -length, -width,  height,
            length,  width,  height,
            -length,  width,  height,
            length, -width,  height,
            length, -width, -height,
            length,  width, -height,
            length, -width,  height,
            length,  width, -height,
            length,  width,  height,
            length, -width, -height,
            -length, -width, -height,
            -length,  width, -height,
            length, -width, -height,
            -length,  width, -height,
            length,  width, -height,
            -length, -width, -height,
            -length, -width,  height,
            -length,  width,  height,
            -length, -width, -height,
            -length,  width,  height,
            -length,  width, -height,
            -length,  width,  height,
            length,  width,  height,
            length,  width, -height,
            -length,  width,  height,
            length,  width, -height,
            -length,  width, -height,
            length, -width,  height,
            -length, -width,  height,
            -length, -width, -height,
            length, -width,  height,
            -length, -width, -height,
            length, -width, -height
        };


        const float triangleNormals[] =
        {
            0.0f, 0.0f, 1.0f,
            0.0f, 0.0f, 1.0f,
            0.0f, 0.0f, 1.0f,
            0.0f, 0.0f, 1.0f,
            0.0f, 0.0f, 1.0f,
            0.0f, 0.0f, 1.0f,
            1.0f, 0.0f, 0.0f,
            1.0f, 0.0f, 0.0f,
            1.0f, 0.0f, 0.0f,
            1.0f, 0.0f, 0.0f,
            1.0f, 0.0f, 0.0f,
            1.0f, 0.0f, 0.0f,
            0.0f, 0.0f, -1.0f,
            0.0f, 0.0f, -1.0f,
            0.0f, 0.0f, -1.0f,
            0.0f, 0.0f, -1.0f,
            0.0f, 0.0f, -1.0f,
            0.0f, 0.0f, -1.0f,
            -1.0f, 0.0f, 0.0f,
            -1.0f, 0.0f, 0.0f,
            -1.0f, 0.0f, 0.0f,
            -1.0f, 0.0f, 0.0f,
            -1.0f, 0.0f, 0.0f,
            -1.0f, 0.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, 1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
            0.0f, -1.0f, 0.0f,
        };

        glNormalPointer( GL_FLOAT, 0, triangleNormals );
        glEnableClientState(GL_NORMAL_ARRAY);
        glVertexPointer(3, GL_FLOAT, 0, triangleVertices);
        glEnableClientState(GL_VERTEX_ARRAY);

        glDrawArrays(GL_TRIANGLES, 0, 36);

        glDisableClientState(GL_VERTEX_ARRAY);
        glDisableClientState(GL_NORMAL_ARRAY);
    }
    //********************************************************************************************************************
    void RenderCoin()
    {
        neT3 t;
        float matrix[16];

        for (int i = 0; i < cur_coins_num; i++)
        {
            t = pCoin[i]->GetTransform();
            matrix[0] = t.rot[0][0];
            matrix[1] = t.rot[0][1];
            matrix[2] = t.rot[0][2];
            matrix[4] = t.rot[1][0];
            matrix[5] = t.rot[1][1];
            matrix[6] = t.rot[1][2];
            matrix[8] = t.rot[2][0];
            matrix[9] = t.rot[2][1];
            matrix[10] = t.rot[2][2];
            matrix[12] = t.pos[0];
            matrix[13] = t.pos[1];
            matrix[14] = t.pos[2];
            matrix[3] = 0.0f;
            matrix[7] = 0.0f;
            matrix[11] = 0.0f;
            matrix[15] = 1.0f;

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,coin_texture[0]);
            glPushMatrix();

                glMultMatrixf(matrix);

                //glRotatef(90,1,0,1);
                glScalef(2.0,2.0,2.0);

                glEnableClientState(GL_TEXTURE_COORD_ARRAY);
                glTexCoordPointer( 2 ,GL_FLOAT, sizeof(float)*8, coin_vec + 6 );

                glEnableClientState(GL_NORMAL_ARRAY);
                glNormalPointer( GL_FLOAT, sizeof(float)*8, coin_vec + 3 );

                glEnableClientState(GL_VERTEX_ARRAY);
                glVertexPointer(3, GL_FLOAT, sizeof(float)*8, coin_vec);

                glDrawElements(GL_TRIANGLES, 300, GL_UNSIGNED_SHORT, coin_indx);

                glDisableClientState(GL_VERTEX_ARRAY);
                glDisableClientState(GL_NORMAL_ARRAY);
                glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glPopMatrix();
            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
        }
    }

     void RenderCoinShadow()
    {
        neT3 t;
        float matrix[16];

        for (int i = 0; i < cur_coins_num; i++)
        {
            t = pCoin[i]->GetTransform();
            matrix[0] = t.rot[0][0];
            matrix[1] = t.rot[0][1];
            matrix[2] = t.rot[0][2];
            matrix[4] = t.rot[1][0];
            matrix[5] = t.rot[1][1];
            matrix[6] = t.rot[1][2];
            matrix[8] = t.rot[2][0];
            matrix[9] = t.rot[2][1];
            matrix[10] = t.rot[2][2];
            matrix[12] = t.pos[0];
            matrix[13] = t.pos[1];
            matrix[14] = t.pos[2];
            matrix[3] = 0.0f;
            matrix[7] = 0.0f;
            matrix[11] = 0.0f;
            matrix[15] = 1.0f;

            glPushMatrix();

                glMultMatrixf(matrix);

                glScalef(2.0,2.0,2.0);

                glEnableClientState(GL_VERTEX_ARRAY);
                glVertexPointer(3, GL_FLOAT, sizeof(float)*8, coin_vec);

                glDrawElements(GL_TRIANGLES, 300, GL_UNSIGNED_SHORT, coin_indx);

                glDisableClientState(GL_VERTEX_ARRAY);

            glPopMatrix();
        }
    }
    //********************************************************************************************************************
    void RenderCubes()
    {
        neT3 t;
        float matrix[16];

        for (int i = 0; i < cur_dices_num; i++)
        {
            t = pCube[i]->GetTransform();
            matrix[0] = t.rot[0][0];
            matrix[1] = t.rot[0][1];
            matrix[2] = t.rot[0][2];
            matrix[4] = t.rot[1][0];
            matrix[5] = t.rot[1][1];
            matrix[6] = t.rot[1][2];
            matrix[8] = t.rot[2][0];
            matrix[9] = t.rot[2][1];
            matrix[10] = t.rot[2][2];
            matrix[12] = t.pos[0];
            matrix[13] = t.pos[1];
            matrix[14] = t.pos[2];
            matrix[3] = 0.0f;
            matrix[7] = 0.0f;
            matrix[11] = 0.0f;
            matrix[15] = 1.0f;

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,cube_texture[0]);
            glPushMatrix();
            glMultMatrixf(matrix);

            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glTexCoordPointer( 2 ,GL_FLOAT, sizeof(float)*8, dice_vec + 6 );

            glEnableClientState(GL_NORMAL_ARRAY);
            glNormalPointer( GL_FLOAT, sizeof(float)*8, dice_vec + 3 );

            glEnableClientState(GL_VERTEX_ARRAY);
            glVertexPointer(3, GL_FLOAT, sizeof(float)*8, dice_vec);

            glDrawElements(GL_TRIANGLES, 600, GL_UNSIGNED_SHORT, dice_indx);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_NORMAL_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glPopMatrix();
            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
        }
    }

    void RenderCubesShadow()
    {
        neT3 t;
        float matrix[16];

        for (int i = 0; i < cur_dices_num; i++)
        {
            t = pCube[i]->GetTransform();
            matrix[0] = t.rot[0][0];
            matrix[1] = t.rot[0][1];
            matrix[2] = t.rot[0][2];
            matrix[4] = t.rot[1][0];
            matrix[5] = t.rot[1][1];
            matrix[6] = t.rot[1][2];
            matrix[8] = t.rot[2][0];
            matrix[9] = t.rot[2][1];
            matrix[10] = t.rot[2][2];
            matrix[12] = t.pos[0];
            matrix[13] = t.pos[1];
            matrix[14] = t.pos[2];
            matrix[3] = 0.0f;
            matrix[7] = 0.0f;
            matrix[11] = 0.0f;
            matrix[15] = 1.0f;

            glPushMatrix();
            glMultMatrixf(matrix);

            glEnableClientState(GL_VERTEX_ARRAY);
            glVertexPointer(3, GL_FLOAT, sizeof(float)*8, dice_vec);

            glDrawElements(GL_TRIANGLES, 600, GL_UNSIGNED_SHORT, dice_indx);

            glDisableClientState(GL_VERTEX_ARRAY);

            glPopMatrix();
        }
    }
    //********************************************************************************************************************
    void RenderFloor()
    {
        neT3 t;
        float matrix[16];
        t = pFloor->GetTransform();

        matrix[0] = t.rot[0][0];
        matrix[1] = t.rot[0][1];
        matrix[2] = t.rot[0][2];
        matrix[4] = t.rot[1][0];
        matrix[5] = t.rot[1][1];
        matrix[6] = t.rot[1][2];
        matrix[8] = t.rot[2][0];
        matrix[9] = t.rot[2][1];
        matrix[10] = t.rot[2][2];
        matrix[12] = t.pos[0];
        matrix[13] = t.pos[1];
        matrix[14] = t.pos[2];
        matrix[3] = 0.0f;
        matrix[7] = 0.0f;
        matrix[11] = 0.0f;
        matrix[15] = 1.0f;

		static float floor_vertex[] =
        {
            FLOOR_SIZE/2, 0, FLOOR_SIZE/2,
            FLOOR_SIZE/2, 0, -FLOOR_SIZE/2,
			-FLOOR_SIZE/2, 0, FLOOR_SIZE/2,
			-FLOOR_SIZE/2, 0, FLOOR_SIZE/2,
			FLOOR_SIZE/2, 0, -FLOOR_SIZE/2,
            -FLOOR_SIZE/2, 0, -FLOOR_SIZE/2
        };

        static float floor_tex_coords[] =
        {
            0,0,
            0,2.5,
            2.5,0,
            2.5,0,
            0,2.5,
            2.5,2.5
        };

        static float floor_normals[] =
        {
            0,1,0,
            0,1,0,
            0,1,0,
            0,1,0
        };

        glEnable(GL_TEXTURE_2D);
        glBindTexture(GL_TEXTURE_2D,table_texture[0]);

        glPushMatrix();
        glMultMatrixf(matrix);

            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glTexCoordPointer( 2 ,GL_FLOAT, 0, floor_tex_coords );

            glEnableClientState(GL_NORMAL_ARRAY);
            glNormalPointer( GL_FLOAT, 0, floor_normals );

            glEnableClientState(GL_VERTEX_ARRAY);
            glVertexPointer(3, GL_FLOAT, 0, floor_vertex);

            glDrawArrays(GL_TRIANGLES, 0, 6);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_NORMAL_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

        glPopMatrix();

        glBindTexture(GL_TEXTURE_2D,0);
        glDisable(GL_TEXTURE_2D);
    }
    //********************************************************************************************************************
    void RenderFlame(int i)
    {
          const float vertices[] = {
            -0.35,-0.6,0,
            0.35,-0.6,0,
            -0.35,0.6,0,
            -0.35,0.6,0,
            0.35,-0.6,0,
            0.35,0.6,0
        };

        const float triangleTexCoordsForFlame [] =
        {
            1,1,0,1,1,0,1,0,0,1,0,0
        };

        glEnable(GL_TEXTURE_2D);
        glBindTexture(GL_TEXTURE_2D,flame_texture[i]);

        glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoordsForFlame);
        glEnableClientState(GL_TEXTURE_COORD_ARRAY);

        glVertexPointer(3, GL_FLOAT, 0, vertices);
        glEnableClientState(GL_VERTEX_ARRAY);

        glDrawArrays(GL_TRIANGLES, 0, 6);

        glDisableClientState(GL_VERTEX_ARRAY);
        glDisableClientState(GL_TEXTURE_COORD_ARRAY);

        glBindTexture(GL_TEXTURE_2D,0);
        glDisable(GL_TEXTURE_2D);
    }

    void RenderCursor()
    {
          const float vertices[] = {
            0.5,0.5,0,
            0.5,-0.5,0,
            -0.5,0.5,0,
            -0.5,-0.5,0,
            0.5,-0.5,0,
            -0.5,0.5,0,
        };

        const float triangleTexCoordsForFlame [] =
        {
            1,1,
            1,0,
            0,1,
            0,0,
            1,0,
            0,1
        };

        glEnable(GL_TEXTURE_2D);
        glBindTexture(GL_TEXTURE_2D,cursor_texture[0]);

        glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoordsForFlame);
        glEnableClientState(GL_TEXTURE_COORD_ARRAY);

        glVertexPointer(3, GL_FLOAT, 0, vertices);
        glEnableClientState(GL_VERTEX_ARRAY);

        glDrawArrays(GL_TRIANGLES, 0, 6);

        glDisableClientState(GL_VERTEX_ARRAY);
        glDisableClientState(GL_TEXTURE_COORD_ARRAY);

        glBindTexture(GL_TEXTURE_2D,0);
        glDisable(GL_TEXTURE_2D);
    }
    //********************************************************************************************************************
    void RenderCandle()
    {
        glEnable(GL_TEXTURE_2D);
        glBindTexture(GL_TEXTURE_2D,wax_texture[0]);
        glPushMatrix();

        glEnableClientState(GL_TEXTURE_COORD_ARRAY);
        glTexCoordPointer( 2 ,GL_FLOAT, sizeof(float)*8, candle_vec + 6 );

        glEnableClientState(GL_NORMAL_ARRAY);
        glNormalPointer( GL_FLOAT, sizeof(float)*8, candle_vec + 3 );

        glEnableClientState(GL_VERTEX_ARRAY);
        glVertexPointer(3, GL_FLOAT, sizeof(float)*8, candle_vec);

        glDrawElements(GL_TRIANGLES, 4296, GL_UNSIGNED_SHORT, candle_indx);

        glDisableClientState(GL_VERTEX_ARRAY);
        glDisableClientState(GL_NORMAL_ARRAY);
        glDisableClientState(GL_TEXTURE_COORD_ARRAY);

        glPopMatrix();
        glBindTexture(GL_TEXTURE_2D,0);
        glDisable(GL_TEXTURE_2D);
    }

    void RenderCandleShadow()
    {
        glPushMatrix();

        glEnableClientState(GL_VERTEX_ARRAY);
        glVertexPointer(3, GL_FLOAT, sizeof(float)*8, candle_vec);

        glDrawElements(GL_TRIANGLES, 4296, GL_UNSIGNED_SHORT, candle_indx);

        glDisableClientState(GL_VERTEX_ARRAY);

        glPopMatrix();
    }
/*
    float   RotateAngle2d(float xa,float za,float xb, float zb)
{
    float gip=sqrt((fabs(xa-xb))*(fabs(xa-xb))+(fabs(za-zb))*(fabs(za-zb)));
    float angle=acos(fabs(xa-xb)/gip)*60;
    if (xa-xb > 0)
        if (za-zb < 0)
            angle=270+angle;
        else
            angle=270-angle;
    else if (za-zb < 0)
        angle = 90 - angle;
    else
        angle = 90 + angle;
    return angle;
}*/

    //********************************************************************************************************************
    void setOrtho()
    {
        glMatrixMode(GL_PROJECTION);
        glLoadIdentity();
        glViewport(0, 0, WidthWindow, HeightWindow);
        glOrthof(0, WidthWindow, HeightWindow, 0, 0, 1);
        glMatrixMode(GL_MODELVIEW);
        glLoadIdentity();
        glDisable(GL_DEPTH_TEST);
    }
    //********************************************************************************************************************
    void setPerspective()
    {
        glViewport(0, 0, WidthWindow, HeightWindow);
        glMatrixMode(GL_PROJECTION);
        glLoadIdentity();
        gluPerspective(30.0f, float(WidthWindow)/float(HeightWindow), 0.1f, ViewDistanse);
        glMatrixMode(GL_MODELVIEW);
        glLoadIdentity();
        glEnable(GL_DEPTH_TEST);
    }
    //********************************************************************************************************************

    float   RotateAngle2d(float xa,float za,float xb, float zb)
    {
        float gip=sqrt((fabs(xa-xb))*(fabs(xa-xb))+(fabs(za-zb))*(fabs(za-zb)));
        float angle=acos(fabs(xa-xb)/gip)*60;
        if (xa-xb > 0)
            if (za-zb < 0)
                angle=270+angle;
            else
                angle=270-angle;
        else if (za-zb < 0)
            angle = 90 - angle;
        else
            angle = 90 + angle;
        return angle;
    }

    static int k=1, c=-1, l=-1;
    static float F = 0 , t=0.0;
	
    void RenderFrame()
    {
        //std::cout << GAME_STATE << endl;
		game_state_manager();
        elapsedTime = GetElapsedTime();

        UpdateObjects();
		
		glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
        if((int)F%3==0)
        {
            if(rand()%2) k *= -1;
            if(rand()%2) c *= -1;
            if(rand()%2) l *= -1;
            lightPos[0] = 5 + c*(rand()%10)/5000.0;
            lightPos[1] = 4.35 + l*(rand()%10)/5000.0;
            lightPos[2] = -0.5 + k*(rand()%10)/5000.0;
        }
		if(easter_flame==1)
		{
			glDisable(GL_LIGHT0);
			lightPos[1] = -20;
		}
		else
		{
			glEnable(GL_LIGHT0);
			lightPos[1] = 4.35 + l*(rand()%10)/5000.0;
		}
        
		if(easter_flame!=1)
        ShadowMatrix(shadowmatrix, planeNormal, lightPos);
       
		setPerspective();

        glClear(GL_STENCIL_BUFFER_BIT | GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
        glLoadIdentity();
		

        glPushMatrix();

        if(GAME_STATE!=MENU)
        {
            cam_x = 18;
            cam_y = 12;
            cam_z = 8;
            look_x = 0;
            look_y = 0;
            look_z = 4;
            t=0.0;
        }
        else
        {
            cam_x = 8*cos(t) + 5;
            cam_y = 10;
            cam_z = 8*sin(t) - 0.5;
            look_x = 5;
            look_y = 4;
            look_z = -0.5;
            t+=0.1*elapsedTime;
            if(t>=2*PI)t=0.0;
        }
        gluLookAt(cam_x,cam_y,cam_z,look_x,look_y,look_z,0,1,0);

        float position[]= {lightPos[0],lightPos[1],lightPos[2],lightPos[3]};
        glLightfv(GL_LIGHT0,GL_POSITION,position);

        glEnable(GL_CULL_FACE);
		
		if(easter_flame!=1)
		{
        glEnable(GL_STENCIL_TEST);

            glStencilFunc(GL_ALWAYS, 0x1, 0xffffffff);
            glStencilOp(GL_REPLACE, GL_REPLACE, GL_REPLACE);

            glEnable(GL_LIGHTING);
            glPushMatrix();
            RenderFloor();
            glPopMatrix();
            glDisable(GL_LIGHTING);
			
		
            glStencilFunc(GL_EQUAL, 0x1, 0xffffffff);
            glStencilOp(GL_KEEP, GL_KEEP, GL_DECR);

            glPushMatrix();

                glMultMatrixf(*shadowmatrix);

                glEnable(GL_BLEND);
                glColor4f(0.0f, 0.0f, 0.0f, 0.3f);
				
				if(GAME_STATE != MENU)
                RenderCoinShadow();
				if(!swapping)
					RenderCubesShadow();

                glPushMatrix();
                    glTranslatef(5,2,-0.5);
                    glScalef(3.9,3.9,3.9);
                    glRotatef(50,0,1,0);
                    RenderCandleShadow();
                glPopMatrix();

                glDisable(GL_BLEND);
                glColor4f(1.0f, 1.0f, 1.0f, 1.0f);

            glPopMatrix();
		
		
        glDisable(GL_STENCIL_TEST);
	}
	else 
	{
			glEnable(GL_LIGHTING);
            glPushMatrix();
            RenderFloor();
            glPopMatrix();
            glDisable(GL_LIGHTING);
	}
	
        glEnable(GL_LIGHTING);
        glEnable(GL_LIGHT1);
        glPushMatrix();
            glTranslatef(5,2,-0.5);
            glScalef(4,4,4);
            glRotatef(50,0,1,0);
            RenderCandle();
        glPopMatrix();
        glDisable(GL_LIGHT1);
		
		if(GAME_STATE != MENU)
        RenderCoin();
		if(!swapping)
			RenderCubes();
        glDisable(GL_LIGHTING);

        glPushMatrix();
        if(GAME_STATE!=MENU)
            glTranslatef(5,4.35,-0.5);
        else
            glTranslatef(0.1*cos(t) + 4.94,4.35,0.1*sin(t) - 0.53);
			glEnable(GL_BLEND);
                if(F>25) F=0;
                glRotatef(180+RotateAngle2d(cam_x,cam_z,3,-4),0,1,0);
                glScalef(0.8,1.0,1.0);
				
				vec3 p1, p2, pc;
				vec3 v1(-1,-1,0), v2(1,-1,0), v3(-1, 1, 0);
				vec3 v12(1,1,0), v22(1,-1,0), v32(-1, 1, 0);
				vec3 n = normal(v1, v2, v3);
				vec3 n2 = normal(v12, v22, v32);
				
				calc_select_line(HeightWindow, mouse[0], mouse[1], p1, p2);
				if((intersect_triangle_line(v1, v2, v3, n, p1, p2, pc) || intersect_triangle_line(v12, v22, v32, n2, p1, p2, pc))&&mousekey[1]) easter_flame++;
				if(easter_flame>1) easter_flame = 0;
				if(easter_flame!=1)
					RenderFlame(int(F));
					
                F += elapsedTime*13;
            glDisable(GL_BLEND);
        glPopMatrix();

        glDisable(GL_CULL_FACE);

        glPopMatrix();

        setOrtho();
		if(easter_flame == 1)
			glColor4f(0.5f, 0.5f, 0.5f, 1.0f);
		else
			glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
			
		//glLoadIdentity();
		
        if(GAME_STATE!=MENU)
        {
            switch (GAME_STATE)
            {
                case IDLE:
                    if(cur_player == 0)
                    {
					
                        if(throw_button_1.isFocused())
                            throw_button_1.render(1);
                        else
                            throw_button_1.render(0);

                        if(throw_coin.isFocused())
                            throw_coin.render(1);
                        else
                            throw_coin.render(0);
                    }
                    else
                    {
                        throw_button_1.render(2);
                        throw_coin.render(2);
                    }
                break;

                case CHOICE_SWAP:
					if(cur_player == 0)
					{
						if(throw_button_1.isFocused())
							throw_button_1.render(1);
						else
							throw_button_1.render(0);
					}	
					else throw_button_1.render(2);
					throw_coin.render(2);
                break;

                default:
                    throw_button_1.render(2);
                    throw_coin.render(2);
                break;

            }

            if(exit_button.isFocused())
                exit_button.render(1);
            else
                exit_button.render(0);
				
			//glLoadIdentity();
            player_dice_panel.render();
			
			glLoadIdentity();
            AI_dice_panel.render();
			
			char text[128];
			char res[128];
           
            if(GAME_STATE == NAME_WINNER)
            {
			
                name_winner_panel.render();
               
			   glColor4f(0.0f, 0.0f, 0.0f, 1.0f);
			   if(Locale)
			   {
					if(winner==0)
					{
						text[0] = 'П'-bp;
						text[1] = 'о'-bp;
						text[2] = 'б'-bp;
						text[3] = 'е'-bp;
						text[4] = 'д'-bp;
						text[5] = 'а'-bp;
						text[6] = '!';
						text[7] = '\0';
					}
					if(winner==1)
					{
						text[0] = 'П'-bp;
						text[1] = 'р'-ap;
						text[2] = 'о'-bp;
						text[3] = 'и'-bp;
						text[4] = 'г'-bp;
						text[5] = 'р'-ap;
						text[6] = 'а'-bp;
						text[7] = 'л'-bp;
						text[8] = '\0';
					}
					if(winner==2)
					{
						text[0] = 'Н'-bp;
						text[1] = 'и'-bp;
						text[2] = 'ч'-ap;
						text[3] = 'ь'-ap;
						text[4] = 'я'-ap;
						text[5] = '\0';
					}
					//strcpy(res, text);
					fontBig->print((WidthWindow-fontBig->StringWidth(text))/2.0, (HeightWindow+fontBig->StringHeight(text))*1.0/5.0, text);
					strcpy(text, "  vs.\0");
					/*
					text[0] = ' ';
					text[1] = 'v';
					text[2] = 's';
					text[3] = '.';
					text[4] = '\0';
					*/
					//sprintf(text, "%s vs. %s", player[0].comb_name, player[1].comb_name);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(player[0].comb_name))/2.0, (HeightWindow+fontMiddle->StringHeight(player[0].comb_name))/2.0-2*fontMiddle->StringHeight(text), player[0].comb_name);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))/2.0-fontMiddle->StringHeight(text), text);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(player[1].comb_name))/2.0, (HeightWindow+fontMiddle->StringHeight(player[1].comb_name))/2.0, player[1].comb_name);

					if(player[0].money==0)
					{
						text[0] = 'Д'-bp;
						text[1] = 'о'-bp;
						text[2] = 'б'-bp;
						text[3] = 'р'-ap;
						text[4] = 'о'-bp;
						text[5] = ' ';
						text[6] = 'п'-bp;
						text[7] = 'о'-bp;
						text[8] = 'ж'-bp;
						text[9] = 'а'-bp;
						text[10] = 'л'-bp;
						text[11] = 'о'-bp;
						text[12] = 'в'-bp;
						text[13] = 'а'-bp;
						text[14] = 'т'-ap;
						text[15] = 'ь'-ap;
						text[16] = '\0';

						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0, text); 
						
						text[0] = 'н'-bp;
						text[1] = 'а'-bp;
						text[2] = ' '-bp;
						text[3] = 'п'-bp;
						text[4] = 'л'-bp;
						text[5] = 'а'-bp;
						text[6] = 'х'-ap;
						text[7] = 'у'-ap;
						text[8] = '!';
						text[9] = '\0';
						
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0+fontMiddle->StringHeight(text), text); 
					}
					else if(player[1].money==0)
					{
						text[0] = 'М'-bp;
						text[1] = 'о'-bp;
						text[2] = 'и'-bp;
						text[3] = ' ';
						text[4] = 'п'-bp;
						text[5] = 'о'-bp;
						text[6] = 'з'-bp;
						text[7] = 'д'-bp;
						text[8] = 'р'-ap;
						text[9] = 'а'-bp;
						text[10] = 'в'-bp;
						text[11] = 'л'-bp;
						text[12] = 'е'-bp;
						text[13] = 'н'-bp;
						text[14] = 'и'-bp;
						text[15] = 'я'-ap;
						text[16] = ',';
						text[17] = '\0';

						//sprintf(text, "Мои поздравления, Капитан!");
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0, text); 
						
						text[0] = 'К'-bp;
						text[1] = 'а'-bp;
						text[2] = 'п'-bp;
						text[3] = 'и'-bp;
						text[4] = 'т'-ap;
						text[5] = 'а'-bp;
						text[6] = 'н'-bp;
						text[7] = '!';
						text[8] = '\0';
						
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0+fontMiddle->StringHeight(text), text); 
					}
			   }
			   else
			   {
					if(winner==0)
						strcpy(text, "You win\0");
		
					if(winner==1)
						strcpy(text, "You lose\0");
			   
					if(winner==2)
						strcpy(text, "Standoff\0");
			   
					fontBig->print((WidthWindow-fontBig->StringWidth(text))/2.0, (HeightWindow+fontBig->StringHeight(text))*1.0/5.0, text);
					
					
					strcpy(text, "  vs.\0");
					/*
					text[0] = ' ';
					text[1] = 'v';
					text[2] = 's';
					text[3] = '.';
					text[4] = '\0';
					*/
					//sprintf(text, "%s vs. %s", player[0].comb_name, player[1].comb_name);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(player[0].comb_name))/2.0, (HeightWindow+fontMiddle->StringHeight(player[0].comb_name))/2.0-2*fontMiddle->StringHeight(text), player[0].comb_name);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))/2.0-fontMiddle->StringHeight(text), text);
					fontMiddle->print((WidthWindow-fontMiddle->StringWidth(player[1].comb_name))/2.0, (HeightWindow+fontMiddle->StringHeight(player[1].comb_name))/2.0, player[1].comb_name);

					if(player[0].money==0)
					{
						sprintf(text, "Welcome\0");
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0, text); 
						sprintf(text, "to the scaffold!\0");
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0+fontMiddle->StringHeight(text), text); 
					}
					else if(player[1].money==0)
					{
						sprintf(text, "Congratulations,\0");
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0, text); 
						sprintf(text, "Captain!\0");
						fontMiddle->print((WidthWindow-fontMiddle->StringWidth(text))/2.0, (HeightWindow+fontMiddle->StringHeight(text))*3.0/5.0+fontMiddle->StringHeight(text), text); 
					}
				}
				   
                glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
				
            }
        }
        else
        {		
            new_game.render();
            exit_game.render();
			/*
			if(sound_button.isFocused())
				sound_button.render(2);
			else
				sound_button.render(sound_button.getState());
				*/
			if(music_button.isFocused())
				music_button.render(2);
			else
				music_button.render(music_button.getState());
        }
		/*
		if(mousekey[1])       
		{
            glTranslatef(mouse[0]+16, mouse[1]+16, 0);
            glScalef(32, 32, 1);
            //glEnable(GL_BLEND);
            RenderCursor();
            //glDisable(GL_BLEND);
        }
		*/
        //if(mouse[0] < WidthWindow-3 && mouse[0] > 2 && mouse[1] < HeightWindow-3 && mouse[1] > 2)
		/*
        if(SDL_GetAppState() & SDL_APPMOUSEFOCUS)
        {
            glTranslatef(mouse[0]+16, mouse[1]+16, 0);
            glScalef(32, 32, 1);
            glEnable(GL_BLEND);
            RenderCursor();
            glDisable(GL_BLEND);
        }

        SDL_GL_SwapBuffers();
*/

	mousekey[1] = false;
	mouse[0] = 0;
	mouse[1] = 0;
    }
	
}

void RenderFrame()
{
    return pd_render::RenderFrame();
}
