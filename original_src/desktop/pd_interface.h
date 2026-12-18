#pragma once
//*******************************//
#include <GL/glew.h>
//*******************************//
#include "pd_render.h"
#include "pd_logic.h"
//*******************************//
using namespace pd_main;
using namespace pd_render;
using namespace pd_logic;
//*******************************//
namespace pd_interface
{
    const float w = 1.0/3.0;
    const float h = 1.0/4.0;
    const float triangleTexCoordsForDice [] =
    {
        w*1+0.01,       h*0+0.03,
        w*2-0.09,       h*0+0.03,
        w*2-0.09,       h*1-0.03,
        w*1+0.01,       h*0+0.03,
        w*2-0.09,       h*1-0.03,
        w*1+0.01,       h*1-0.03,

        w*1+0.02,       h*1-0.02,
        w*2-0.10,       h*1-0.02,
        w*2-0.10,       h*2-0.08,
        w*1+0.02,       h*1-0.02,
        w*2-0.10,       h*2-0.08,
        w*1+0.02,       h*2-0.08,

        w*2+0.02,       h*3-0.01,
        w*3-0.09,       h*3-0.01,
        w*3-0.09,       h*4-0.07,
        w*2+0.02,       h*3-0.01,
        w*3-0.09,       h*4-0.07,
        w*2+0.02,       h*4-0.07,

        w*0+0.1,       h*3+0.005,
        w*1-0.04,       h*3+0.005,
        w*1-0.04,       h*4-0.095,
        w*0+0.1,       h*3+0.005,
        w*1-0.04,       h*4-0.095,
        w*0+0.1,       h*4-0.095,

        w*1+0.03,       h*3-0.01,
        w*2-0.07,       h*3-0.01,
        w*2-0.07,       h*4-0.095,
        w*1+0.03,       h*3-0.01,
        w*2-0.07,       h*4-0.095,
        w*1+0.03,       h*4-0.095,

        w*1+0.025,       h*2-0.005,
        w*2-0.075,       h*2-0.005,
        w*2-0.075,       h*3-0.09,
        w*1+0.025,       h*2-0.005,
        w*2-0.075,       h*3-0.09,
        w*1+0.025,       h*3-0.09,
    };
    const float triangleTexCoordsForTable [] =
    {
        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,

        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,

        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,

        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,

        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,

        2.5, 2.5,
        0, 2.5,
        0, 0,
        2.5, 2.5,
        0, 0,
        2.5, 0,
    };
//*******************************//
    struct button
    {
        int x,y,width,height;

        void render();

        bool isFocused()
        {
            return (( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
    };

    struct throw_button : button
    {
        GLuint texture[3];
        void render(int i)
        {
            const float triangleVertices [] =
            {
                x,y,
                x+width,y,
                x+width,y+height,
                x,y,
                x+width,y+height,
                x,y+height
            };

            const float triangleTexCoords [] =
            {
                0,0,
                1,0,
                1,1,
                0,0,
                1,1,
                0,1
            };

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture[i]);


            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
        }
    };

    struct menu_button : button
    {
        char name[16];

        void render()
        {
            if(( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ))
                glColor3f(1.0f, 0.2f, 0.2f);
            else
                glColor3f(1.0f, 1.0f, 1.0f);

            freetype::print(fontMenu, x + 0.8*fontMenu.h, HeightWindow - y - 1.5*fontMenu.h, "%s", name);
            glColor3f(1.0f, 1.0f, 1.0f);
        }
    };

        struct Name_Winner_Panel : button
    {
        GLuint texture;
        void render()
        {
            const float triangleVertices [] =
            {
                x,y,
                x+width,y,
                x+width,y+height,
                x,y,
                x+width,y+height,
                x,y+height
            };

            const float triangleTexCoords [] =
            {
                0,0,
                1,0,
                1,1,
                0,0,
                1,1,
                0,1
            };

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
        }
    };

    struct Dice_Panel
    {
        int x,y,width,height,dice_width,dice_height,dice_x[CUBES_NUM],dice_y[CUBES_NUM];
        int up_side[CUBES_NUM],cur_dices_num;
        GLuint texture;
        GLuint texture_windows;
        void clear_up_side()
        {
            for(int i=0; i<CUBES_NUM; i++)
                up_side[i] = 0;
            cur_dices_num = 0;
        }
        void set_up_side(int* cubes)
        {
            for(int i=0; i<CUBES_NUM; i++)
                up_side[i] = cubes[i];
        }
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
    };

    struct Player_Dice_Panel : Dice_Panel
    {
        void render()
        {
            const float triangleVertices [] =
            {
                x,y,
                x+width,y,
                x+width,y+height,
                x,y,
                x+width,y+height,
                x,y+height
            };

            const float triangleTexCoords [] =
            {
                0,0,
                1,0,
                1,1,
                0,0,
                1,1,
                0,1
            };

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);

            const float triangleVertices_forDice [] =
            {
                0,0,
                dice_width,0,
                dice_width,dice_height,
                0,0,
                dice_width,dice_height,
                0,dice_height
            };

            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forDice);
            glEnableClientState(GL_VERTEX_ARRAY);
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);

            for(int i=0; i<CUBES_NUM; i++)
            {
                if(up_side[i] > 0)
                {
                    glPushMatrix();
                    glTranslatef(dice_x[i],dice_y[i],0);

                    glEnable(GL_TEXTURE_2D);
                    glBindTexture(GL_TEXTURE_2D,cube_texture[0]);

                    glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoordsForDice + (up_side[i]-1)*3*sizeof(float) );

                    glDrawArrays(GL_TRIANGLES, 0, 6);

                    glBindTexture(GL_TEXTURE_2D,0);
                    glDisable(GL_TEXTURE_2D);
                    glPopMatrix();
                }
                if(up_side[i] < 0)
                {
                    if(GAME_STATE == CHOICE_SWAP)
                    {
                        glPushMatrix();
                        glTranslatef(dice_x[i],dice_y[i],0);

                        glEnable(GL_TEXTURE_2D);
                        glBindTexture(GL_TEXTURE_2D,cube_texture[1]);

                        glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoordsForDice + ((-1)*up_side[i]-1)*3*sizeof(float) );

                        glDrawArrays(GL_TRIANGLES, 0, 6);

                        glBindTexture(GL_TEXTURE_2D,0);
                        glDisable(GL_TEXTURE_2D);
                        glPopMatrix();
                    }
                }
            }
    /*Пробую текстуру */
            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture_windows);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
    /*Пробую текстуру */

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            print(fontSmall, width + 4, 34, "Gold: %d\nRate: %d", player[0].money, player[0].rate);
        }

        int player_swap()
        {
            for(int i=0; i<CUBES_NUM; i++)
                if(( mouse[0]>dice_x[i] && mouse[0]<dice_x[i]+dice_width ) && ( mouse[1]>dice_y[i] && mouse[1]<dice_y[i]+dice_height ))
                {
                    if(up_side[i]!=0) return i;
                    else return -1;
                }

            return -1;
        }
    };

    struct AI_Dice_Panel : Dice_Panel
    {
        void render()
        {
            const float triangleVertices [] =
            {
                x,y,
                x+width,y,
                x+width,y+height,
                x,y,
                x+width,y+height,
                x,y+height
            };

            const float triangleTexCoords [] =
            {
                0,0,
                1,0,
                1,1,
                0,0,
                1,1,
                0,1
            };

            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);

            const float triangleVertices_forDice [] =
            {
                0,0,
                dice_width,0,
                dice_width,dice_height,
                0,0,
                dice_width,dice_height,
                0,dice_height
            };

            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forDice);
            glEnableClientState(GL_VERTEX_ARRAY);
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);

            for(int i=0; i<CUBES_NUM; i++)
            {
                if(up_side[i]!=0)
                {
                    glPushMatrix();
                    glTranslatef(dice_x[i],dice_y[i],0);

                    glEnable(GL_TEXTURE_2D);
                    glBindTexture(GL_TEXTURE_2D,cube_texture[0]);

                    glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoordsForDice + (up_side[i]-1)*3*sizeof(float) );

                    glDrawArrays(GL_TRIANGLES, 0, 6);

                    glBindTexture(GL_TEXTURE_2D,0);
                    glDisable(GL_TEXTURE_2D);
                    glPopMatrix();
                }
            }

    /*Пробую текстуру */
            glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,texture_windows);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
    /*Пробую текстуру */


            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            print(fontSmall, width + 4, HeightWindow - 30, "Gold: %d\nRate: %d", player[1].money, player[1].rate);
        }
    };
//*******************************//
    extern throw_button throw_button_1, throw_coin, exit_button;
    extern menu_button new_game, exit_game;
    extern Player_Dice_Panel player_dice_panel;
    extern AI_Dice_Panel AI_dice_panel;
    extern Name_Winner_Panel name_winner_panel;
}

