#include <SDL/SDL.h>
#include <iostream>
#include <tokamak.h>

#include "pd_main.h"
#include "pd_render.h"
#include "pd_interface.h"
#include "pd_logic.h"
#include "pd_physic.h"
#include "pd_models.h"

using namespace std;
using namespace pd_logic;
using namespace pd_main;
using namespace pd_physic;
using namespace pd_interface;

namespace pd_render
{
    freetype::font_data fontBig, fontMiddle, fontSmall, fontMenu;

    GLuint cube_texture[2], table_texture[1], wax_texture[1], flame_texture[75], coin_texture[1], cursor_texture[1];
    GLint TextureFilterMIN,TextureFilterMAG,g_nMaxAnisotropy;

    float shadowmatrix[4][4];
    float lightPos[4] = {3.0f, 4.1f, -4.0f, 1.0f};
    float planeNormal[4] = {0.0f, 1.0f, 0.0f, 0.0f};
    float cam_x = 18, cam_y = 15, cam_z = 17, look_x = 2, look_y = 0, look_z = 5;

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
            SDL_FreeSurface( TextureImage);
        return texture;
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

                glDrawElements(GL_TRIANGLES, 300, GL_UNSIGNED_INT, coin_indx);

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

                glDrawElements(GL_TRIANGLES, 300, GL_UNSIGNED_INT, coin_indx);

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

            glDrawElements(GL_TRIANGLES, 600, GL_UNSIGNED_INT, dice_indx);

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

            glDrawElements(GL_TRIANGLES, 600, GL_UNSIGNED_INT, dice_indx);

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
            -FLOOR_SIZE/2, 0, -FLOOR_SIZE/2,
            -FLOOR_SIZE/2, 0, FLOOR_SIZE/2
        };

        static float floor_tex_coords[] =
        {
            2.5,0,
            2.5,2.5,
            0,2.5,
            0,0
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

            glDrawArrays(GL_QUADS, 0, 4);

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

        glDrawElements(GL_TRIANGLES, 4296, GL_UNSIGNED_INT, candle_indx);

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

        glDrawElements(GL_TRIANGLES, 4296, GL_UNSIGNED_INT, candle_indx);

        glDisableClientState(GL_VERTEX_ARRAY);

        glPopMatrix();
    }

    //********************************************************************************************************************
    void setOrtho()
    {
        glMatrixMode(GL_PROJECTION);
        glLoadIdentity();
        glViewport(0, 0, WidthWindow, HeightWindow);
        glOrtho(0, WidthWindow, HeightWindow, 0, 0, 1);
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

    float RotateAngle2d(float xa,float za,float xb, float zb)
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
        elapsedTime = GetElapsedTime();

        UpdateObjects();

        if((int)F%3==0)
        {
            if(rand()%2) k *= -1;
            if(rand()%2) c *= -1;
            if(rand()%2) l *= -1;
            lightPos[0] = 3 + c*(rand()%10)/5000.0;
            lightPos[1] = 4.35 + l*(rand()%10)/5000.0;
            lightPos[2] = -4 + k*(rand()%10)/5000.0;

        }

        ShadowMatrix(shadowmatrix, planeNormal, lightPos);
        setPerspective();

        glClear(GL_STENCIL_BUFFER_BIT | GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
        glLoadIdentity();

        glPushMatrix();

        if(GAME_STATE!=MENU)
        {
            cam_x = 18;
            cam_y = 15;
            cam_z = 17;
            look_x = 2;
            look_y = 0;
            look_z = 5;
            t=0.0;
        }
        else
        {
            cam_x = 8*cos(t) + 3;
            cam_y = 10;
            cam_z = 8*sin(t) - 4;
            look_x = 3;
            look_y = 4;
            look_z = -4;
            t+=0.1*elapsedTime;
            if(t>=2*PI)t=0.0;
        }
        gluLookAt(cam_x,cam_y,cam_z,look_x,look_y,look_z,0,1,0);

        float position[]= {lightPos[0],lightPos[1],lightPos[2],lightPos[3]};
        glLightfv(GL_LIGHT0,GL_POSITION,position);

        glEnable(GL_CULL_FACE);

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

                RenderCoinShadow();
                RenderCubesShadow();

                glPushMatrix();
                    glTranslatef(3,2,-4);
                    glScalef(3.9,3.9,3.9);
                    glRotatef(50,0,1,0);
                    RenderCandleShadow();
                glPopMatrix();

                glDisable(GL_BLEND);
                glColor4f(1.0f, 1.0f, 1.0f, 1.0f);

            glPopMatrix();

        glDisable(GL_STENCIL_TEST);

        glEnable(GL_LIGHTING);
        glEnable(GL_LIGHT1);
        glPushMatrix();
            glTranslatef(3,2,-4);
            glScalef(4,4,4);
            glRotatef(50,0,1,0);
            RenderCandle();
        glPopMatrix();
        glDisable(GL_LIGHT1);

        RenderCoin();
        RenderCubes();
        glDisable(GL_LIGHTING);

        glPushMatrix();
        if(GAME_STATE!=MENU)
            glTranslatef(3,4.35,-4);
        else
            glTranslatef(0.1*cos(t) + 2.94,4.35,0.1*sin(t) - 4.03);
            glEnable(GL_BLEND);
                if(F>=25) F=0;
                glRotatef(180+RotateAngle2d(cam_x,cam_z,3,-4),0,1,0);
                glScalef(0.8,1.0,1.0);
                RenderFlame(int(F));
                F += elapsedTime*13;
            glDisable(GL_BLEND);
        glPopMatrix();

        glDisable(GL_CULL_FACE);

        glPopMatrix();

        setOrtho();

        if(GAME_STATE!=MENU)
        {
            switch (GAME_STATE)
            {
                case IDLE:
                    if(cur_player == 0)
                    {
                        if(throw_button_1.isFocused() && (SDL_GetAppState() & SDL_APPMOUSEFOCUS))
                            throw_button_1.render(1);
                        else
                            throw_button_1.render(0);

                        if(throw_coin.isFocused() && (SDL_GetAppState() & SDL_APPMOUSEFOCUS))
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
                    if(throw_button_1.isFocused() && (SDL_GetAppState() & SDL_APPMOUSEFOCUS))
                        throw_button_1.render(1);
                    else
                        throw_button_1.render(0);
                    throw_coin.render(2);
                break;

                default:
                    throw_button_1.render(2);
                    throw_coin.render(2);
                break;

            }

            if(exit_button.isFocused() && (SDL_GetAppState() & SDL_APPMOUSEFOCUS))
                exit_button.render(1);
            else
                exit_button.render(0);

            player_dice_panel.render();
            AI_dice_panel.render();
            if(GAME_STATE == NAME_WINNER)
            {
                name_winner_panel.render();
                glColor3f(0.0f, 0.0f, 0.0f);
                if(winner==0)freetype::print(fontBig, WidthWindow/2 - 8/3.5*fontBig.h, HeightWindow/2+fontBig.h/2, " You win");
                if(winner==1)freetype::print(fontBig, WidthWindow/2 - 8/3.5*fontBig.h, HeightWindow/2+fontBig.h/2, " You lose");
                if(winner==2)freetype::print(fontBig, WidthWindow/2 - 8/3.5*fontBig.h, HeightWindow/2+fontBig.h/2, "Standoff");

                freetype::print(fontMiddle, WidthWindow/2 - (strlen(player[0].comb_name)+strlen(player[1].comb_name)+5)/3.5*fontMiddle.h, HeightWindow/2-0.5*fontBig.h, "%s vs. %s", player[0].comb_name, player[1].comb_name);

                if(player[0].money==0)
                    freetype::print(fontMiddle, WidthWindow/2 - 24/3.5*fontMiddle.h, HeightWindow/2-fontBig.h, "Welcome to the scaffold!");
                else if(player[1].money==0)
                    freetype::print(fontMiddle, WidthWindow/2 - 24/3.5*fontMiddle.h, HeightWindow/2-fontBig.h, "Congratulations, Captain!");
                glColor3f(1.0f, 1.0f, 1.0f);
            }
        }
        else
        {
            new_game.render();
            exit_game.render();
        }
        //if(mouse[0] < WidthWindow-3 && mouse[0] > 2 && mouse[1] < HeightWindow-3 && mouse[1] > 2)
        if(SDL_GetAppState() & SDL_APPMOUSEFOCUS)
        {
            glTranslatef(mouse[0]+16, mouse[1]+16, 0);
            glScalef(32, 32, 1);
            glEnable(GL_BLEND);
            RenderCursor();
            glDisable(GL_BLEND);
        }

        SDL_GL_SwapBuffers();

    }

}
