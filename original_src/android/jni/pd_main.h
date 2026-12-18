#pragma once
//*******************************//

#include "app.h"

//*******************************//
#define CUBES_NUM   5
#define CUBES_SIZE  1.0f
#define FLOOR_SIZE  100.0f
#define FLOOR_H     1.0f
#define COINS_MAX   40
#define RATE_MAX    10
//*******************************//
#define ONE_COUPLE  0
#define TWO_COUPLE  1
#define TRIAD       2
#define STRAIGHT    3
#define FULL        4
#define CARE        5
#define POKER       6
//*******************************//
#define MENU       -1
#define IDLE        0
#define FIRST_THROW 1
#define CHOICE_SWAP 2
#define SEC_THROW   3
#define CALC_RESULT 4
#define NAME_WINNER 5
//*******************************//
#define PI 3.1415926535897932f
//*******************************//

namespace pd_main
{
    extern int WidthWindow;
    extern int HeightWindow;
    extern float elapsedTime;
    extern bool done;
    //extern SDL_Event event;
    extern int ViewDistanse;
    extern bool swapping;
    extern float shadowmatrix[4][4];
    extern float lightPos[4];
    extern float planeNormal[4];
    extern float cam_x, cam_y, cam_z, look_x, look_y, look_z;
    extern int cur_coins_num;
    extern int mouse[2];
    extern bool mousekey[6];
	extern bool mousekey[6];
	extern int easter_flame;
	//*******************************//
    void key_down_manager(float X, float Y, bool push);
    float GetElapsedTime();
}
//*******************************//
