#pragma once
//*******************************//
//#include <GL/glew.h>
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
    struct throw_button
    {
        int x,y,width,height;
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
        bool isFocused()
        {
            return (( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
    };
	
	struct state_button: public throw_button
	{
		bool state;
		
		void ChangeState()
		{
			state = !state;
		}
		
		bool getState()
		{
			return state;
		}
	};

    struct menu_button
    {
        int x,y,width,height;
        char name[16];
        void render()
        {
		
            if(( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ))
                glColor4f(1.0f, 0.2f, 0.2f, 1.0f);
            else
			{
				if(easter_flame == 1)
					glColor4f(0.5f, 0.5f, 0.5f, 1.0f);
				else
					glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
			}
            //fontMenu->print(x + 0.8*fontMenu->FontSize, HeightWindow - y - 1.5*fontMenu->FontSize, L"%s", name);
			//char text[256];
			//sprintf(text, "%s", name);		
			fontMenu->print(x, y, name);
            //glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
	/*			
			const float vertices[] = {
            width,height,0,
            width,0,0,
            0,height,0,
            0,0,0,
            width,0,0,
            0,height,0,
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
	
		glLoadIdentity();
		glTranslatef(x, y, 0);
		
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
		*/
		//glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
		if(easter_flame == 1)
			glColor4f(0.5f, 0.5f, 0.5f, 1.0f);
		else
			glColor4f(1.0f, 1.0f, 1.0f, 1.0f);
        }
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
    };

    struct Player_Dice_Panel
    {
        int x,y,width,height,dice_width,dice_height,dice_x[CUBES_NUM],dice_y[CUBES_NUM];
        int up_side[CUBES_NUM],cur_dices_num;
        GLuint texture;
        GLuint texture_windows;
		GLuint textures_coins[2];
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

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			const float triangleVertices_forGold [] =
            {
                x+width+8*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+40*HeightWindow/480,
                x+width+8*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+40*HeightWindow/480,
                x+width+8*HeightWindow/480,y+40*HeightWindow/480
            };
			
			glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,textures_coins[0]);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forGold);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
 
            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			const float triangleVertices_forRate [] =
            {
                x+width+4*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+84*HeightWindow/480,
                x+width+4*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+84*HeightWindow/480,
                x+width+4*HeightWindow/480,y+84*HeightWindow/480
            };
			
			glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,textures_coins[1]);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forRate);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
 
            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			char text[16];

			sprintf(text, "\nx%d\n\nx%d", player[0].money, player[0].rate);
            fontSmall->print(width + 42*HeightWindow/480, y, text);
        }
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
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

    struct Name_Winner_Panel
    {
        int x,y,width,height;
        int texture;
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
        bool isPressed()
        {
            return ( mousekey[1]&&( mouse[0]>x && mouse[0]<x+width ) && ( mouse[1]>y && mouse[1]<y+height ) );
        }
    };

    struct AI_Dice_Panel
    {
        int x,y,width,height,dice_width,dice_height,dice_x[CUBES_NUM],dice_y[CUBES_NUM];
        int up_side[CUBES_NUM];
        GLuint texture;
        GLuint texture_windows;
		GLuint textures_coins[2];
        void clear_up_side()
        {
            for(int i=0; i<CUBES_NUM; i++)
                up_side[i] = 0;
        }
        void set_up_side(int* cubes)
        {
            for(int i=0; i<CUBES_NUM; i++)
                up_side[i] = cubes[i];
        }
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
 
            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			const float triangleVertices_forGold [] =
            {
                x+width+8*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+40*HeightWindow/480,
                x+width+8*HeightWindow/480,y+8*HeightWindow/480,
                x+width+40*HeightWindow/480,y+40*HeightWindow/480,
                x+width+8*HeightWindow/480,y+40*HeightWindow/480
            };
			
			glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,textures_coins[0]);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forGold);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
 
            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			const float triangleVertices_forRate [] =
            {
                x+width+4*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+84*HeightWindow/480,
                x+width+4*HeightWindow/480,y+44*HeightWindow/480,
                x+width+44*HeightWindow/480,y+84*HeightWindow/480,
                x+width+4*HeightWindow/480,y+84*HeightWindow/480
            };
			
			glEnable(GL_TEXTURE_2D);
            glBindTexture(GL_TEXTURE_2D,textures_coins[1]);

            glTexCoordPointer( 2, GL_FLOAT, 0, triangleTexCoords );
            glEnableClientState(GL_TEXTURE_COORD_ARRAY);
            glVertexPointer(2, GL_FLOAT, 0, triangleVertices_forRate);
            glEnableClientState(GL_VERTEX_ARRAY);

            glEnable(GL_BLEND);
            glDrawArrays(GL_TRIANGLES, 0, 6);
            glDisable(GL_BLEND);

            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);

            glBindTexture(GL_TEXTURE_2D,0);
            glDisable(GL_TEXTURE_2D);
 
            glDisableClientState(GL_VERTEX_ARRAY);
            glDisableClientState(GL_TEXTURE_COORD_ARRAY);
			
			char text[16];
			sprintf(text, "\nx%d\n\nx%d", player[1].money, player[1].rate);
           fontSmall->print(width + 42*HeightWindow/480, y, text);
        }
    };
//*******************************//
    extern throw_button throw_button_1, throw_coin, exit_button;
    extern menu_button new_game, exit_game;
    extern Player_Dice_Panel player_dice_panel;
    extern AI_Dice_Panel AI_dice_panel;
    extern Name_Winner_Panel name_winner_panel;
	extern state_button music_button, sound_button;
}

