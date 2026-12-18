//#include <GL/glew.h>
#include "pd_physic.h"
#include <stdlib.h>
#include <iostream>
#include <sys/time.h>
//*******************************//
#include "pd_main.h"
#include "pd_interface.h"
#include "pd_logic.h"

//*******************************//

using namespace std;
using namespace pd_interface;
using namespace pd_logic;
using namespace pd_physic;
//*******************************//
namespace pd_main
{

    int WidthWindow = 320;
    int HeightWindow = 240;
    float elapsedTime;
    bool done = false;
    //SDL_Event event;
    int ViewDistanse = 250;
    bool swapping = false;
    float shadowmatrix[4][4];
    float lightPos[4] = {3.0f, 4.1f, -4.0f, 1.0f};
    float planeNormal[4] = {0.0f, 1.0f, 0.0f, 0.0f};
    float cam_x = 18, cam_y = 15, cam_z = 17, look_x = 2, look_y = 0, look_z = 5;
    int cur_coins_num = 0;
    int mouse[2];
    bool mousekey[6]; //Константы: SDL_BUTTON_LEFT = 1, SDL_BUTTON_MIDDLE = 2, SDL_BUTTON_RIGHT = 3, SDL_BUTTON_WHEELUP = 4, SDL_BUTTON_WHEELDOWN = 5
    int Coins_Num = 0;
	bool init = false;
	int easter_flame = 0;
//*******************************//

    unsigned long GetTickCount()
    {
        struct timeval tv;
        gettimeofday(&tv,NULL);
        return (tv.tv_sec*1000+tv.tv_usec/1000);
    }

    float GetElapsedTime()
    {
        static int oldTime = GetTickCount();
        int newTime = GetTickCount();
        float result = (newTime - oldTime) / 1000.0f;
        oldTime = newTime;
        return result;
    }

    static void window_resized(int w, int h)
    {
        //SDL_SetVideoMode(w, h, 32, SDL_OPENGL | SDL_RESIZABLE);
        glClear(GL_COLOR_BUFFER_BIT);
        //SDL_GL_SwapBuffers();

        throw_button_1.x = WidthWindow - 128*HeightWindow/480;
        throw_button_1.width = 128*HeightWindow/480;
        throw_button_1.y = HeightWindow - 128*HeightWindow/480;
        throw_button_1.height = 128*HeightWindow/480;


        throw_coin.x = WidthWindow - 128*HeightWindow/480 - 96*HeightWindow/480;
        throw_coin.width = 96*HeightWindow/480;
        throw_coin.y = HeightWindow - 96*HeightWindow/480;
        throw_coin.height = 96*HeightWindow/480;

		sound_button.x = WidthWindow - 72*HeightWindow/480;
        sound_button.width = 72*HeightWindow/480;
        sound_button.y = 0;
        sound_button.height = 72*HeightWindow/480;

		music_button.x = WidthWindow - 72*HeightWindow/480;
        music_button.width = 72*HeightWindow/480;
        music_button.y = 0;
        music_button.height = 72*HeightWindow/480;
/*
        music_button.x = WidthWindow - 72 - 72;
        music_button.width = 72;
        music_button.y = 0;
        music_button.height = 72;
*/
        exit_button.x = WidthWindow - 96*HeightWindow/480;
        exit_button.width = 96*HeightWindow/480;
        exit_button.y = 0;
        exit_button.height = 96*HeightWindow/480;

        if((WidthWindow*1.0)/(HeightWindow*1.0)>640.0/480.0)
            {
                name_winner_panel.height = HeightWindow;
                name_winner_panel.width = name_winner_panel.height*4.0/3.0;
                name_winner_panel.y = 0;
                name_winner_panel.x = (WidthWindow - name_winner_panel.width)/2;
            }
            else
            {
                name_winner_panel.width = WidthWindow;
                name_winner_panel.height = name_winner_panel.width*3.0/4.0;
                name_winner_panel.x = 0;
                name_winner_panel.y = (HeightWindow - name_winner_panel.height)/2;
            }

        int size_per = 12*HeightWindow/480, size_height = 96*HeightWindow/480, size_dice = size_height - 2*size_per;
        player_dice_panel.x = 0;
        player_dice_panel.y = HeightWindow - size_height;
        player_dice_panel.width = CUBES_NUM*(size_per+size_dice)+size_per;
        player_dice_panel.height = size_height;
        player_dice_panel.dice_width = size_dice;
        player_dice_panel.dice_height = size_dice;
        player_dice_panel.dice_x[0] = player_dice_panel.x+size_per;
        player_dice_panel.dice_y[0] = player_dice_panel.y+size_per;
        player_dice_panel.dice_x[1] = player_dice_panel.dice_x[0]+size_per+player_dice_panel.dice_width;
        player_dice_panel.dice_y[1] = player_dice_panel.dice_y[0];
        player_dice_panel.dice_x[2] = player_dice_panel.dice_x[1]+size_per+player_dice_panel.dice_width;
        player_dice_panel.dice_y[2] = player_dice_panel.dice_y[0];
        player_dice_panel.dice_x[3] = player_dice_panel.dice_x[2]+size_per+player_dice_panel.dice_width;
        player_dice_panel.dice_y[3] = player_dice_panel.dice_y[0];
        player_dice_panel.dice_x[4] = player_dice_panel.dice_x[3]+size_per+player_dice_panel.dice_width;
        player_dice_panel.dice_y[4] = player_dice_panel.dice_y[0];

        AI_dice_panel.x = 0;
        AI_dice_panel.y = 0;
        AI_dice_panel.width = 5*(size_per+size_dice)+size_per;
        AI_dice_panel.height = size_height;
        AI_dice_panel.dice_width = size_dice;
        AI_dice_panel.dice_height = size_dice;
        AI_dice_panel.dice_x[0] = AI_dice_panel.x+size_per;
        AI_dice_panel.dice_y[0] = AI_dice_panel.y+size_per;
        AI_dice_panel.dice_x[1] = AI_dice_panel.dice_x[0]+size_per+AI_dice_panel.dice_width;
        AI_dice_panel.dice_y[1] = AI_dice_panel.dice_y[0];
        AI_dice_panel.dice_x[2] = AI_dice_panel.dice_x[1]+size_per+AI_dice_panel.dice_width;
        AI_dice_panel.dice_y[2] = AI_dice_panel.dice_y[0];
        AI_dice_panel.dice_x[3] = AI_dice_panel.dice_x[2]+size_per+AI_dice_panel.dice_width;
        AI_dice_panel.dice_y[3] = AI_dice_panel.dice_y[0];
        AI_dice_panel.dice_x[4] = AI_dice_panel.dice_x[3]+size_per+AI_dice_panel.dice_width;
        AI_dice_panel.dice_y[4] = AI_dice_panel.dice_y[0];

        new_game.width = fontMenu->StringWidth(new_game.name);
        new_game.height = fontMenu->StringHeight(new_game.name);
        new_game.x = (WidthWindow-new_game.width)/2.0;
        new_game.y = 40+new_game.height;

		exit_game.width = fontMenu->StringWidth(exit_game.name);
        exit_game.height = fontMenu->StringHeight(exit_game.name);
        exit_game.x = (WidthWindow-exit_game.width)/2.0;
        exit_game.y = 40+3*exit_game.height;

    }

    void key_down_manager(float X, float Y, bool push)
    {
        mouse[0]=(int)X;
        mouse[1]=(int)Y;
		mousekey[1]=!push;


        if(throw_button_1.isPressed() && GAME_STATE==IDLE && cur_player==0)
        {
            if(player[1].money >= player[0].rate)
            {
                player[1].rate += player[0].rate;
                player[1].money -= player[0].rate;
            }
            else
            {
                player[1].rate += player[1].money;
                player[1].money = 0;
            }
            for(int i=cur_coins_num; i<cur_coins_num+player[0].rate;i++)
                    addCoin(i);

                cur_coins_num += player[0].rate;

                cur_dices_num = CUBES_NUM;
                GAME_STATE++;
                resetDices();
        }
        if(player_dice_panel.isPressed() && GAME_STATE==CHOICE_SWAP && cur_player==0 && player[0].money>0)
        {
            int choice_dice = player_dice_panel.player_swap();
            if(choice_dice!=-1 && player_dice_panel.up_side[choice_dice]>0)
            {
                player_dice_panel.up_side[choice_dice] *= -1;
                player_dice_panel.cur_dices_num++;
                addCoin(cur_coins_num);
                cur_coins_num++;
                player[0].rate++;
                player[0].money--;
                choice_dice = -1;
            }
            if(choice_dice!=-1  && player_dice_panel.up_side[choice_dice]<0)
            {
                player_dice_panel.up_side[choice_dice] *= -1;
                player_dice_panel.cur_dices_num--;
                cur_coins_num--;
                player[0].rate--;
                player[0].money++;
                delCoin(cur_coins_num);
            }
        }
        if(throw_button_1.isPressed() && GAME_STATE==CHOICE_SWAP && cur_player==0)
        {
            swapping = false;
			GAME_STATE++;
			resetDices();
        }
        if(name_winner_panel.isPressed() && GAME_STATE==NAME_WINNER)
        {
            GAME_STATE = IDLE;
            if(player[0].money == 0 || player[1].money == 0)
            {
                GAME_STATE = MENU;

                player[0].reset();
                player[1].reset();
            }
            player[0].clear_up_side();
            player[1].clear_up_side();
            player_dice_panel.clear_up_side();
            AI_dice_panel.clear_up_side();
        }
        if(throw_coin.isPressed() && (GAME_STATE==IDLE) && (cur_player==0) && (cur_coins_num < COINS_MAX) &&  (player[0].money > 0) && (player[0].rate<RATE_MAX))
        {
            addCoin(cur_coins_num);
            cur_coins_num++;
            player[0].rate++;
            player[0].money--;
        }
		if(music_button.isPressed() && GAME_STATE==MENU)
        {
			music_button.ChangeState();
			Music = music_button.getState();
			FILE * conf;
			conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "w");
			fprintf(conf, "%d %d", Music, Sound);
			fclose(conf);
        }
		if(sound_button.isPressed() && GAME_STATE==MENU)
        {
			sound_button.ChangeState();
			Sound = sound_button.getState();
			FILE * conf;
			conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "w");
			fprintf(conf, "%d %d", Music, Sound);
			fclose(conf);
        }
        if((exit_button.isPressed() && GAME_STATE != MENU) || GAME_STATE == MENU)
        {
            swapping = false;
            player[0].reset();
            player[1].reset();
            player[0].clear_up_side();
            player[1].clear_up_side();
            player_dice_panel.clear_up_side();
            AI_dice_panel.clear_up_side();
            if(cur_coins_num > 0)
            {
                for(int i=0; i<cur_coins_num; i++)
                    delCoin(i);
                cur_coins_num = 0;
            }
            cur_dices_num = 0;
            cur_player = 0;
            resetDices();
            GAME_STATE = MENU;
        }
        if(new_game.isPressed() && GAME_STATE==MENU)
        {
            GAME_STATE = IDLE;
            player[0].clear_up_side();
            player[1].clear_up_side();
            player_dice_panel.clear_up_side();
            AI_dice_panel.clear_up_side();
        }
        if(exit_game.isPressed() && GAME_STATE==MENU)
        {
           done=true;
		   KillPhysics();

			for(int i=0; i<25; i++)
				glDeleteTextures(1,&flame_texture[i]);
			glDeleteTextures(1,&coin_texture[0]);
			glDeleteTextures(1,&wax_texture[0]);
			glDeleteTextures(1,&table_texture[0]);
			glDeleteTextures(1,&cube_texture[0]);
			glDeleteTextures(1,&cube_texture[1]);
			//glDeleteTextures(1,&cursor_texture[0]);
			glDeleteTextures(1,&throw_button_1.texture[0]);
			glDeleteTextures(1,&throw_button_1.texture[1]);
			glDeleteTextures(1,&throw_button_1.texture[2]);
			glDeleteTextures(1,&throw_coin.texture[0]);
			glDeleteTextures(1,&throw_coin.texture[1]);
			glDeleteTextures(1,&throw_coin.texture[2]);
			glDeleteTextures(1,&exit_button.texture[0]);
			glDeleteTextures(1,&exit_button.texture[1]);
			glDeleteTextures(1,&player_dice_panel.texture);
			glDeleteTextures(1,&AI_dice_panel.texture);
			glDeleteTextures(1,&player_dice_panel.textures_coins[0]);
			glDeleteTextures(1,&player_dice_panel.textures_coins[1]);
			glDeleteTextures(1,&AI_dice_panel.textures_coins[0]);
			glDeleteTextures(1,&AI_dice_panel.textures_coins[1]);
			glDeleteTextures(1,&player_dice_panel.texture_windows);
			glDeleteTextures(1,&AI_dice_panel.texture_windows);
			glDeleteTextures(1,&sound_button.texture[0]);
			glDeleteTextures(1,&sound_button.texture[1]);
			glDeleteTextures(1,&sound_button.texture[2]);
			glDeleteTextures(1,&music_button.texture[2]);
			glDeleteTextures(1,&music_button.texture[0]);
			glDeleteTextures(1,&music_button.texture[1]);

			exit(0);
        }
        //mousekey[1] = true;
    }


    int main()
    {
        glHint(GL_LINE_SMOOTH_HINT,GL_NICEST);
        glHint(GL_POINT_SMOOTH_HINT,GL_NICEST);
        //glHint(GL_POLYGON_SMOOTH_HINT,GL_NICEST);
        glHint(GL_PERSPECTIVE_CORRECTION_HINT, GL_NICEST);

        glShadeModel(GL_SMOOTH);
        glClearColor(0.0, 0.0, 0.0, 1.0);
        glClearStencil(0);
        //glClearDepth(1.0f);
        glDepthFunc(GL_LEQUAL);
        glEnable(GL_NORMALIZE);

        TextureFilterMIN=GL_LINEAR_MIPMAP_LINEAR,TextureFilterMAG=GL_LINEAR;

        float ambient[4] = {0.3, 0.3, 0.3, 1.0};
        glLightfv(GL_LIGHT0,GL_AMBIENT,ambient);
        float diffuse[4] = {0.8, 0.6, 0.3, 1.0};
        glLightfv(GL_LIGHT0,GL_DIFFUSE,diffuse);
        float specular[4] = {0.3, 0.3, 0.3, 1.0};
        glLightfv(GL_LIGHT0, GL_SPECULAR,  specular );
        float position[]= {lightPos[0],lightPos[1],lightPos[2],lightPos[3]};
        glLightfv(GL_LIGHT0,GL_POSITION,position);

        diffuse[0] = 0.6;
        diffuse[1] = 0.3;
        diffuse[2] = 0.0;
        glLightfv(GL_LIGHT1,GL_DIFFUSE,diffuse);
        float pos[] = {6.0f, 3.0f, 5.0f, 1.0f};
        glLightfv(GL_LIGHT1,GL_POSITION,pos);

        glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        glEnable(GL_LIGHT0);
        glEnable(GL_COLOR_MATERIAL);

		coin_texture[0] = textures_link[39];
        wax_texture[0] = textures_link[38];
        cube_texture[0] = textures_link[26];
        cube_texture[1] = textures_link[27];
        table_texture[0] = textures_link[0];

        throw_button_1.texture[0] = textures_link[28];
        throw_button_1.texture[1] = textures_link[29];
        throw_button_1.texture[2] = textures_link[30];

        throw_coin.texture[0] = textures_link[31];
        throw_coin.texture[1] = textures_link[32];
        throw_coin.texture[2] = textures_link[33];

        exit_button.texture[0] = textures_link[34];
        exit_button.texture[1] = textures_link[35];

        player_dice_panel.texture = textures_link[36];
        player_dice_panel.texture_windows = textures_link[37];
		player_dice_panel.textures_coins[0] = coin_texture[0];
		player_dice_panel.textures_coins[1] = textures_link[45];

        AI_dice_panel.texture = player_dice_panel.texture;
        AI_dice_panel.texture_windows = player_dice_panel.texture_windows;
		AI_dice_panel.textures_coins[0] = player_dice_panel.textures_coins[0];
		AI_dice_panel.textures_coins[1] = player_dice_panel.textures_coins[1];

        name_winner_panel.texture = textures_link[40];

		sound_button.texture[1] = textures_link[41];
		sound_button.texture[0] = textures_link[42];
		sound_button.texture[2] = textures_link[46];

		music_button.texture[1] = textures_link[43];
		music_button.texture[0] = textures_link[44];
		music_button.texture[2] = textures_link[47];

		for(int i=1; i<=25; i++)
            flame_texture[i-1] = textures_link[i];

		fontBig = new w_Font;
		fontMiddle = new w_Font;
		fontSmall = new w_Font;
		fontMenu = new w_Font;

		fontBig->LoadFont("/data/data/com.LongIntStudio.DicePokerPremium/BetinaScriptRegular.ttf", 72*HeightWindow/480, 1, 1);
		fontMiddle->LoadFont("/data/data/com.LongIntStudio.DicePokerPremium/BetinaScriptRegular.ttf", 32*HeightWindow/480, 1, 1);
		fontSmall->LoadFont("/data/data/com.LongIntStudio.DicePokerPremium/BetinaScriptRegular.ttf", 24*HeightWindow/480, 1, 1);
		fontMenu->LoadFont("/data/data/com.LongIntStudio.DicePokerPremium/BetinaScriptRegular.ttf", 50*HeightWindow/480, 1, 1);


		FILE * conf;
		conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "r");
		if (conf == NULL)
		{
			Music = true;
			Sound = true;
			sound_button.state = true;
			music_button.state = true;
			conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "w");
			fprintf(conf, "%d %d", Music, Sound);
		}
		else
		{
			fscanf(conf, "%d %d", &Music, &Sound);
			sound_button.state = Sound;
			music_button.state = Music;
		}
		fclose(conf);

		//ToggleMusic(Music);


		char text[16];

		if(Locale)
		{
			text[0] = 'Н'-bp;
			text[1] = 'о'-bp;
			text[2] = 'в'-bp;
			text[3] = 'а'-bp;
			text[4] = 'я'-ap;
			text[5] = ' ';
			text[6] = 'и'-bp;
			text[7] = 'г'-bp;
			text[8] = 'р'-ap;
			text[9] = 'а'-bp;
			text[10] = '\0';
			strcpy(new_game.name, text);
			text[0] = 'В'-bp;
			text[1] = 'ы'-ap;
			text[2] = 'х'-ap;
			text[3] = 'о'-bp;
			text[4] = 'д'-bp;
			text[5] = '\0';
			strcpy(exit_game.name, text);
		}
		else
		{
			strcpy(new_game.name, "New game");
			strcpy(exit_game.name, "Exit");
		}

        window_resized(WidthWindow, HeightWindow);





        srand(GetTickCount());

		if(!init)
		{
			init = true;
			GAME_STATE = MENU;
			player_dice_panel.clear_up_side();
			AI_dice_panel.clear_up_side();
			player[0].clear_up_side();
			player[1].clear_up_side();
			player[0].reset();
			player[1].reset();
			cur_dices_num = 0;
			cur_player = 0;
			InitPhysics();
		}

		easter_flame = 0;

        srand(time(NULL));

        //KillPhysics();

        return 0;
    }

}
//*******************************//
int main()
{
    return pd_main::main();
}

void key_down_manager(float X, float Y, bool push)
{
    return pd_main::key_down_manager(X, Y, push);
}

void SetSurfaceSize(int width, int height) {
	pd_main::WidthWindow = width;
	pd_main::HeightWindow = height;
}
