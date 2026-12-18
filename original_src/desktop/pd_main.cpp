#include <tokamak.h>
#include <GL/glew.h>
#include <iostream>
#include <sys/time.h>
//*******************************//
#include "pd_main.h"
#include "pd_interface.h"
#include "pd_logic.h"
#include "pd_physic.h"
//*******************************//
using namespace std;
using namespace pd_interface;
using namespace pd_logic;
using namespace pd_physic;
//*******************************//
namespace pd_main
{

    int WidthWindow = 800;
    int HeightWindow = 480;
    float elapsedTime;
    bool done = false;
    SDL_Event event;
    int ViewDistanse = 250;
    bool swapping = false;
    int cur_coins_num = 0;
    int mouse[2];
    bool mousekey[6]; //Константы: SDL_BUTTON_LEFT = 1, SDL_BUTTON_MIDDLE = 2, SDL_BUTTON_RIGHT = 3, SDL_BUTTON_WHEELUP = 4, SDL_BUTTON_WHEELDOWN = 5
    int Coins_Num = 0;

    //SDL_Surface *screen = NULL;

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
        SDL_SetVideoMode(w, h, 32, SDL_OPENGL | SDL_RESIZABLE);
        glClear(GL_COLOR_BUFFER_BIT);
        SDL_GL_SwapBuffers();

        throw_button_1.x = WidthWindow - 128;
        throw_button_1.width = 128;
        throw_button_1.y = HeightWindow - 128;
        throw_button_1.height = 128;


        throw_coin.x = WidthWindow - 128 - 96;
        throw_coin.width = 96;
        throw_coin.y = HeightWindow - 96;
        throw_coin.height = 96;

        exit_button.x = WidthWindow - 64;
        exit_button.width = 64;
        exit_button.y = 0;
        exit_button.height = 64;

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
        //name_winner_panel.x = 0;
        //name_winner_panel.width = WidthWindow;
       // name_winner_panel.y = 0;
       // name_winner_panel.height = HeightWindow;

        int size_per = 8, size_height = 64, size_dice = size_height - 2*size_per;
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
        //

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

        fontMenu.init("data/Pirates_Font.ttf",  18*WidthWindow/800);

        new_game.width = fontMenu.h*8;
        new_game.height = fontMenu.h*2;
        new_game.x = (WidthWindow-new_game.width)/2.0;
        new_game.y = 60+fontMenu.h;

        exit_game.width = fontMenu.h*4;
        exit_game.height = fontMenu.h*2;
        exit_game.x = (WidthWindow-exit_game.width)/2.0;
        exit_game.y = 60+4*fontMenu.h;

        if((WidthWindow*1.0)/(HeightWindow*1.0)>640.0/480.0)
            {
                fontBig.init("data/Pirates_Font.ttf",  (HeightWindow*4.0/3.0)/12);
                fontMiddle.init("data/Pirates_Font.ttf", (HeightWindow*4.0/3.0)/40);
            }
            else
            {
                fontBig.init("data/Pirates_Font.ttf",  WidthWindow/8);
                fontMiddle.init("data/Pirates_Font.ttf", WidthWindow/35);
            }

    }

    void KeyDownManager()
    {
        switch (event.type)
        {
        case SDL_QUIT:
            done=true;
            break;

        case SDL_KEYDOWN:
            if(event.key.keysym.sym == SDLK_ESCAPE)
                done=true;
            break;

        case SDL_MOUSEBUTTONDOWN:
            mousekey[event.button.button] = true;
            break;

        case SDL_MOUSEBUTTONUP:
            mousekey[event.button.button] = false;
            break;

        case SDL_MOUSEMOTION:
            mouse[0]=event.button.x;
            mouse[1]=event.button.y;
            break;

        case SDL_VIDEORESIZE:
        {
            //int Wp = WidthWindow, Hp = HeightWindow;
            WidthWindow = (int)event.resize.w;
            HeightWindow = (int)event.resize.h;
            //if(((Wp < WidthWindow || Wp > WidthWindow) && Hp == HeightWindow) || ((WidthWindow*1.0)/(HeightWindow*1.0) < 1.0)) HeightWindow = 9*WidthWindow/15;
            //if((Wp == WidthWindow && (Hp < HeightWindow || Hp > HeightWindow)) || ((WidthWindow*1.0)/(HeightWindow*1.0) > 2.0)) WidthWindow = 15*HeightWindow/9;
            if(WidthWindow < 800) WidthWindow = 800;
            if(HeightWindow < 480) HeightWindow = 480;
            window_resized(WidthWindow, HeightWindow);
            break;
        }
        default:
            break;
        }

        if(throw_button_1.isPressed() && GAME_STATE==IDLE && cur_player==0)
        {
            if(player[1].money >= player[0].rate)
            {
                player[1].rate += player[0].rate;
                player[1].money -= player[0].rate;
            }
            else
            {
                //GAME_STATE = CALC_RESULT;
                //winner = 0;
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
                delObj(pCoin,cur_coins_num);
            }
        }
        if(throw_button_1.isPressed() && GAME_STATE==CHOICE_SWAP && cur_player==0)
        {
            swapping = false;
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
        if(exit_button.isPressed())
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
                    delObj(pCoin,i);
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
        }
        mousekey[1] = false;
    }

    int main()
    {
        if(SDL_Init(SDL_INIT_VIDEO) < 0)
        {
            printf("Error while initializing SDL: %sn",SDL_GetError());
            exit(1);
        }

        SDL_GL_SetAttribute(SDL_GL_SWAP_CONTROL, 1);

        bool multisample_enabled = false;

        if(multisample_enabled)
        {
            SDL_GL_SetAttribute(SDL_GL_MULTISAMPLEBUFFERS, 1);
            SDL_GL_SetAttribute(SDL_GL_MULTISAMPLESAMPLES, 4);
        }

        SDL_GL_SetAttribute(SDL_GL_DOUBLEBUFFER, true);
        SDL_GL_SetAttribute(SDL_GL_RED_SIZE, 5);
        SDL_GL_SetAttribute(SDL_GL_GREEN_SIZE, 6);
        SDL_GL_SetAttribute(SDL_GL_BLUE_SIZE, 5);
        SDL_GL_SetAttribute( SDL_GL_STENCIL_SIZE, 8 );


        if(SDL_SetVideoMode(WidthWindow,HeightWindow,32, SDL_OPENGL | SDL_RESIZABLE) == NULL)
        {
            printf("Error while setting up video mode: %sn", SDL_GetError());
            exit(1);
        }

        SDL_WM_SetCaption("Dice Poker (by WhiteProjects)", "Dice Poker");
        //SDL_WM_SetIcon(SDL_LoadBMP("data/button_throw_2.bmp"), 0);

        SDL_Surface *window_icon;
        window_icon = SDL_LoadBMP("data/icon_1.bmp");
        SDL_SetColorKey(window_icon, SDL_SRCCOLORKEY, SDL_MapRGB(window_icon->format, 0, 0, 0));
        SDL_WM_SetIcon(window_icon,NULL);

        if(multisample_enabled)
        {
            glEnable(GL_MULTISAMPLE);
            glEnable(GL_LINE_SMOOTH);
            glEnable(GL_POINT_SMOOTH);
            glEnable(GL_POLYGON_SMOOTH);
        }

        glHint(GL_LINE_SMOOTH_HINT,GL_NICEST);
        glHint(GL_POINT_SMOOTH_HINT,GL_NICEST);
        glHint(GL_POLYGON_SMOOTH_HINT,GL_NICEST);
        glHint(GL_PERSPECTIVE_CORRECTION_HINT, GL_NICEST);

        glShadeModel(GL_SMOOTH);
        glClearColor(0.0, 0.0, 0.0, 1.0);
        glClearStencil(0);
        glClearDepth(1.0f);
        glDepthFunc(GL_LEQUAL);
        glEnable(GL_NORMALIZE);

        TextureFilterMIN=GL_LINEAR_MIPMAP_LINEAR,TextureFilterMAG=GL_LINEAR;
        //TextureFilterMIN=GL_LINEAR,TextureFilterMAG=GL_LINEAR;

        float ambient[4] = {0.3, 0.3, 0.3, 1.0};
        glLightfv(GL_LIGHT0,GL_AMBIENT,ambient);
        float diffuse[4] = {0.8, 0.6, 0.3, 1.0};
        glLightfv(GL_LIGHT0,GL_DIFFUSE,diffuse);
        float specular[4] = {0.3, 0.3, 0.3, 1.0};
        glLightfv(GL_LIGHT0, GL_SPECULAR,  specular );
        float position[]= {lightPos[0],lightPos[1],lightPos[2],lightPos[3]};
        glLightfv(GL_LIGHT0,GL_POSITION,position);

        //glLightfv(GL_LIGHT1,GL_AMBIENT,ambient);
        diffuse[0] = 0.6;
        diffuse[1] = 0.3;
        diffuse[2] = 0.0;
        glLightfv(GL_LIGHT1,GL_DIFFUSE,diffuse);
        float pos[] = {6.0f, 3.0f, 5.0f, 1.0f};
        glLightfv(GL_LIGHT1,GL_POSITION,pos);

        glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        glEnable(GL_LIGHT0);
        glEnable(GL_COLOR_MATERIAL);

        fontSmall.init("data/Pirates_Font.ttf", 18);

        //cube_texture[0] = LoadTexture("data/cube_texture_4.bmp",0x2901);
        char name[] = {"data/flame/fire1_ 01.bmp"};
        for(int i=0; i<25; i++)
        {
            flame_texture[i] = LoadTexture(name,0x2901);
            if(name[19] < '9') name[19]++;
            else name[19] = '0';
            if((i+2)%10 == 0 && i>=8) name[18]++;
        }
        coin_texture[0] = LoadTexture("data/coin_texture_1.bmp",0x2901);
        wax_texture[0] = LoadTexture("data/wax_texture_1.bmp",0x2901);
        cube_texture[0] = LoadTexture("data/cube_texture_1.bmp",0x2901);
        cube_texture[1] = LoadTexture("data/cube_texture_lock_1.bmp",0x2901);
        table_texture[0] = LoadTexture("data/table_texture_1.bmp",0x2901);
        cursor_texture[0] = LoadTexture("data/cursor_1.bmp",0x2901);

        throw_button_1.texture[0] = LoadTexture("data/button_throw_1.bmp",0x2901);
        throw_button_1.texture[1] = LoadTexture("data/button_throw_active_1.bmp",0x2901);
        throw_button_1.texture[2] = LoadTexture("data/button_throw_lock_1.bmp",0x2901);

        throw_coin.texture[0] = LoadTexture("data/button_rate_1.bmp",0x2901);
        throw_coin.texture[1] = LoadTexture("data/button_rate_active_1.bmp",0x2901);
        throw_coin.texture[2] = LoadTexture("data/button_rate_lock_1.bmp",0x2901);

        exit_button.texture[0] = LoadTexture("data/button_exit_1.bmp",0x2901);
        exit_button.texture[1] = LoadTexture("data/button_exit_active_1.bmp",0x2901);

        player_dice_panel.texture = LoadTexture("data/box_texture_1.bmp",0x2901);
        player_dice_panel.texture_windows = LoadTexture("data/frame_texture_1.bmp",0x2901);
        AI_dice_panel.texture = player_dice_panel.texture;
        AI_dice_panel.texture_windows = player_dice_panel.texture_windows;
        name_winner_panel.texture = LoadTexture("data/final_texture_1.bmp",0x2901);

        strcpy(new_game.name, "New Game");
        //new_game.texture = name_winner_panel.texture;
        strcpy(exit_game.name, "Exit");
       // exit_game.texture = name_winner_panel.texture;

        window_resized(WidthWindow, HeightWindow);

        player_dice_panel.clear_up_side();
        AI_dice_panel.clear_up_side();

        player[0].clear_up_side();
        player[1].clear_up_side();
        player[0].reset();
        player[1].reset();

        srand(GetTickCount());

        //GAME_STATE = IDLE;
        GAME_STATE = MENU;
        cur_dices_num = 0;
        cur_player = 0;

        InitPhysics();

        srand(time(NULL));

        SDL_ShowCursor(SDL_DISABLE);

        while(!done)
        {
            while(SDL_PollEvent(&event))
                KeyDownManager();

            GameStateManager();
            RenderFrame();
        }

        for(int i=0; i<25; i++)
            glDeleteTextures(1,&flame_texture[i]);
        glDeleteTextures(1,&coin_texture[0]);
        glDeleteTextures(1,&wax_texture[0]);
        glDeleteTextures(1,&table_texture[0]);
        glDeleteTextures(1,&cube_texture[0]);
        glDeleteTextures(1,&cube_texture[1]);
        glDeleteTextures(1,&cursor_texture[0]);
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

        KillPhysics();
        SDL_Quit();

        return 0;
    }

}
//*******************************//
int main(int argc, char *argv[])
{
    return pd_main::main();
}
