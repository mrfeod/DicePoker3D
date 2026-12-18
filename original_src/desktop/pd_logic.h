#pragma once
//*******************************//
#include "pd_main.h"
//*******************************//
namespace pd_logic
{
    class players
    {
    public:
        int money;
        int rate;
        int comb;
        int force;
        int up_side[CUBES_NUM];
        char comb_name[16];

        void calc_combination();

        void clear_up_side()
        {
            for(int i=0; i<CUBES_NUM; i++)
                up_side[i] = 0;

        }
        void reset()
        {
            money = COINS_MAX/2;
            rate = 0;
        }
    };
//*******************************//
    extern int cur_dices_num;
    extern int cur_player;
    extern int winner;
    extern int GAME_STATE;
    extern players player[2];
//*******************************//
    void GameStateManager();
}
