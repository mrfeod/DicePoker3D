#include "pd_logic.h"
#include "pd_physic.h"
#include "pd_interface.h"
#include "pd_render.h"

using namespace pd_physic;
using namespace pd_interface;
using namespace pd_render;

#include <iostream>
using namespace std;

namespace pd_logic
{

    int cur_dices_num;
    int cur_player;
    int winner;
    int GAME_STATE;
    players player[2];

    void mult_matrix_and_vector(float matrix[9],float vector[3], float rez[3])
    {
        rez[0] = matrix[0]*vector[0]+matrix[3]*vector[1]+matrix[6]*vector[2];
        rez[1] = matrix[1]*vector[0]+matrix[4]*vector[1]+matrix[7]*vector[2];
        rez[2] = matrix[2]*vector[0]+matrix[5]*vector[1]+matrix[8]*vector[2];
    }

    int compare_int (const void * a, const void * b)
    {
        return ( *(int*)a > *(int*)b );
    }

    int compare_float (const void * a, const void * b)
    {
        return ( *(float*)a > *(float*)b );
    }

    void check_cubes_state()
    {
        int idle = 1;
        for(int i=0; i<cur_dices_num; i++)
            idle *= pCube[i]->IsIdle();

        if(idle)
        {
            for(int i=0; i<cur_dices_num; i++)
            {
                float matrix[9];
                neT3 t = pCube[i]->GetTransform();
                matrix[0] = t.rot[0][0];
                matrix[1] = t.rot[0][1];
                matrix[2] = t.rot[0][2];
                matrix[3] = t.rot[1][0];
                matrix[4] = t.rot[1][1];
                matrix[5] = t.rot[1][2];
                matrix[6] = t.rot[2][0];
                matrix[7] = t.rot[2][1];
                matrix[8] = t.rot[2][2];

                float normals[6][3];
                float point_to[3];
                float tmp[3];

                point_to[0] = 0;
                point_to[1] = 1;
                point_to[2] = 0;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[0][k] = tmp[k];

                point_to[0] = 0;
                point_to[1] = -1;
                point_to[2] = 0;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[1][k] = tmp[k];

                point_to[0] = 1;
                point_to[1] = 0;
                point_to[2] = 0;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[2][k] = tmp[k];

                point_to[0] = -1;
                point_to[1] = 0;
                point_to[2] = 0;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[3][k] = tmp[k];

                point_to[0] = 0;
                point_to[1] = 0;
                point_to[2] = 1;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[4][k] = tmp[k];

                point_to[0] = 0;
                point_to[1] = 0;
                point_to[2] = -1;
                mult_matrix_and_vector(matrix,point_to,tmp);
                for(int k=0; k<3; k++)
                    normals[5][k] = tmp[k];

                int max_normal_index = 0;
                for(int i=1; i<6; i++)
                    if(normals[max_normal_index][1]<normals[i][1])
                        max_normal_index = i;

                switch (max_normal_index)
                {
                    case 0:
                        player[cur_player].up_side[i] = 2;
                    break;

                    case 1:
                        player[cur_player].up_side[i] = 5;
                    break;

                    case 2:
                        player[cur_player].up_side[i] = 3;
                    break;

                    case 3:
                        player[cur_player].up_side[i] = 4;
                    break;

                    case 4:
                        player[cur_player].up_side[i] = 1;
                    break;

                    case 5:
                        player[cur_player].up_side[i] = 6;
                    break;
                }
            }

            qsort(player[cur_player].up_side, 5, sizeof(int), compare_int);
            if(cur_player == 0)player_dice_panel.cur_dices_num = 0;

            cur_dices_num = 0;

            if(cur_player==0)
            {
                player_dice_panel.set_up_side(player[0].up_side);
                cur_player=1;
                if(GAME_STATE==1)
                    GAME_STATE=0;
                else if(GAME_STATE==3)
                    GAME_STATE=2;
            }
            else
            {
                AI_dice_panel.set_up_side(player[1].up_side);
                cur_player=0;
                GAME_STATE++;
            }
        }
    }

    void players::calc_combination()
    {
        comb = -1;
        force = -1;

        if((up_side[0]==up_side[1])&&
                (up_side[1]==up_side[2])&&
                (up_side[2]==up_side[3])&&
                (up_side[3]==up_side[4]))
        {
			comb = POKER;
            force = up_side[0];
        }
        else if(((up_side[0]==up_side[1])&&
                 (up_side[1]==up_side[2])&&
                 (up_side[2]==up_side[3]))||
                ((up_side[1]==up_side[2])&&
                 (up_side[2]==up_side[3])&&
                 (up_side[3]==up_side[4])))
        {
			comb = CARE;
            force = up_side[2];
        }
        else if(((up_side[0]==up_side[1])&&((up_side[2]==up_side[3])&&(up_side[3]==up_side[4])))||
                (((up_side[0]==up_side[1])&&(up_side[1]==up_side[2]))&&(up_side[3]==up_side[4])))
        {			
			comb = FULL;
            force = up_side[0]+up_side[4];
        }
        else if((up_side[0]==up_side[1]-1)&&
                (up_side[0]==up_side[2]-2)&&
                (up_side[0]==up_side[3]-3)&&
                (up_side[0]==up_side[4]-4))
        {
			comb = STRAIGHT;
            force = up_side[0];
        }
        else if(((up_side[0]==up_side[1])&&(up_side[1]==up_side[2]))||
                ((up_side[1]==up_side[2])&&(up_side[2]==up_side[3]))||
                ((up_side[2]==up_side[3])&&(up_side[3]==up_side[4])))
        {
			comb = TRIAD;
            force = up_side[2];
        }
        else if(((up_side[0]==up_side[1])&&((up_side[2]==up_side[3])||(up_side[3]==up_side[4])))||
                ((up_side[1]==up_side[2])&&(up_side[3]==up_side[4])))
        {
			comb = TWO_COUPLE;
            force = up_side[1] + up_side[3];
        }
        else if((up_side[0]==up_side[1])||(up_side[1]==up_side[2]))
        {
			comb = ONE_COUPLE;
            force = up_side[1];
        }
        else if((up_side[2]==up_side[3])||(up_side[3]==up_side[4]))
        {
			comb = ONE_COUPLE;
            force = up_side[3];
        }
        else
        {
			comb = -1;
            force = up_side[0]+up_side[1]+up_side[2]+up_side[3]+up_side[4];
        }

	 }

    void AI_swap()
    {
        cur_dices_num = 0;

        if((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&
                (player[cur_player].up_side[1]==player[cur_player].up_side[2])&&
                (player[cur_player].up_side[2]==player[cur_player].up_side[3])&&
                (player[cur_player].up_side[3]==player[cur_player].up_side[4]))
        {
            cur_dices_num = 0;
        }
        else if((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&
                (player[cur_player].up_side[1]==player[cur_player].up_side[2])&&
                (player[cur_player].up_side[2]==player[cur_player].up_side[3]))
        {
            if(player[cur_player].money>0)
            {
                cur_dices_num = 1;
                player[1].up_side[4]=0;
            }
        }
        else if((player[cur_player].up_side[1]==player[cur_player].up_side[2])&&
                (player[cur_player].up_side[2]==player[cur_player].up_side[3])&&
                (player[cur_player].up_side[3]==player[cur_player].up_side[4]))
        {
            if(player[cur_player].money>0)
            {
                cur_dices_num = 1;
                player[1].up_side[0]=0;
            }
        }
        else if(((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&((player[cur_player].up_side[2]==player[cur_player].up_side[3])&&(player[cur_player].up_side[3]==player[cur_player].up_side[4])))||
                (((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&(player[cur_player].up_side[1]==player[cur_player].up_side[2]))&&(player[cur_player].up_side[3]==player[cur_player].up_side[4])))
        {
            cur_dices_num = 0;
        }
        else if((player[cur_player].up_side[0]==player[cur_player].up_side[1]-1)&&
                (player[cur_player].up_side[0]==player[cur_player].up_side[2]-2)&&
                (player[cur_player].up_side[0]==player[cur_player].up_side[3]-3)&&
                (player[cur_player].up_side[0]==player[cur_player].up_side[4]-4))
        {
            cur_dices_num = 0;
        }
        else if((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&(player[cur_player].up_side[1]==player[cur_player].up_side[2]))
        {
            if(player[cur_player].money>1)
            {
                cur_dices_num = 2;
                player[1].up_side[3]=0;
                player[1].up_side[4]=0;
            }
        }
        else if((player[cur_player].up_side[1]==player[cur_player].up_side[2])&&(player[cur_player].up_side[2]==player[cur_player].up_side[3]))
        {
            if(player[cur_player].money>1)
            {
                cur_dices_num = 2;
                player[1].up_side[0]=0;
                player[1].up_side[4]=0;
            }
        }
        else if((player[cur_player].up_side[2]==player[cur_player].up_side[3])&&(player[cur_player].up_side[3]==player[cur_player].up_side[4]))
        {
            if(player[cur_player].money>1)
            {
                cur_dices_num = 2;
                player[1].up_side[0]=0;
                player[1].up_side[1]=0;
            }
        }
        else if((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&(player[cur_player].up_side[2]==player[cur_player].up_side[3]))
        {
            if(player[cur_player].money>0)
            {
                cur_dices_num = 1;
                player[1].up_side[4]=0;
            }
        }
        else if((player[cur_player].up_side[0]==player[cur_player].up_side[1])&&(player[cur_player].up_side[3]==player[cur_player].up_side[4]))
        {
            if(player[cur_player].money>0)
            {
                cur_dices_num = 1;
                player[1].up_side[2]=0;
            }
        }
        else if((player[cur_player].up_side[1]==player[cur_player].up_side[2])&&(player[cur_player].up_side[3]==player[cur_player].up_side[4]))
        {
            if(player[cur_player].money>0)
            {
                cur_dices_num = 1;
                player[1].up_side[0]=0;
            }
        }
        else if(player[cur_player].up_side[0]==player[cur_player].up_side[1])
        {
            if(player[cur_player].money>2)
            {
                cur_dices_num = 3;
                player[1].up_side[2]=0;
                player[1].up_side[3]=0;
                player[1].up_side[4]=0;
            }
        }
        else if(player[cur_player].up_side[1]==player[cur_player].up_side[2])
        {
            if(player[cur_player].money>2)
            {
                cur_dices_num = 3;
                player[1].up_side[0]=0;
                player[1].up_side[3]=0;
                player[1].up_side[4]=0;
            }
        }
        else if(player[cur_player].up_side[2]==player[cur_player].up_side[3])
        {
            if(player[cur_player].money>2)
            {
                cur_dices_num = 3;
                player[1].up_side[0]=0;
                player[1].up_side[1]=0;
                player[1].up_side[4]=0;
            }
        }
        else if(player[cur_player].up_side[3]==player[cur_player].up_side[4])
        {
            if(player[cur_player].money>2)
            {
                cur_dices_num = 3;
                player[1].up_side[0]=0;
                player[1].up_side[1]=0;
                player[1].up_side[2]=0;
            }
        }
        else
        {
            if(player[cur_player].money>4)
            {
                cur_dices_num = 5;
                player[1].up_side[0]=0;
                player[1].up_side[1]=0;
                player[1].up_side[2]=0;
                player[1].up_side[3]=0;
                player[1].up_side[4]=0;
            }
        }

        player[cur_player].rate+=cur_dices_num;
        player[cur_player].money-=cur_dices_num;
        cur_coins_num += cur_dices_num;
        for(int i = cur_coins_num-cur_dices_num; i<cur_coins_num; i++)
            addCoin(i);
    }

    int AnotherPlayer(int k)
    {
        if(k == 0)
            return 1;
        else
            return 0;
    }

    void game_state_manager()
    {
        switch(GAME_STATE)
        {
        case MENU:
        {
            break;
        }
        case IDLE:
        {
            if(cur_player==1)
            {
                cur_dices_num = CUBES_NUM;
                GAME_STATE++;
                resetDices();
            }
            break;
        }

        case FIRST_THROW:
            check_cubes_state();
            break;

        case SEC_THROW:
            check_cubes_state();
            break;

        case CHOICE_SWAP:
            if(cur_player==0)
            {
                swapping = true;
				/*
                while(swapping&&!done)
                {
                    RenderFrame();
                    while(SDL_PollEvent(&event))
                        key_down_manager();
                }
				*/
                if(GAME_STATE!=MENU)
                {
                    cur_dices_num = player_dice_panel.cur_dices_num;
                    memcpy(player[cur_player].up_side,player_dice_panel.up_side,sizeof(int)*CUBES_NUM);
                }
            }
            else
            {
                AI_swap();
                memcpy(AI_dice_panel.up_side,player[cur_player].up_side,sizeof(int)*CUBES_NUM);
            }

            if(GAME_STATE!=MENU)
            {
                qsort(player[cur_player].up_side,CUBES_NUM,sizeof(int),compare_int);
				if(!swapping)
					GAME_STATE++;
				resetDices();
            }
            break;

        case CALC_RESULT:
            player[0].calc_combination();
            player[1].calc_combination();
            GAME_STATE++;

            winner = -1;
            if(player[0].comb > player[1].comb) winner = 0;
            if(player[1].comb > player[0].comb) winner = 1;
            if(player[0].comb == player[1].comb)
            {
                if(player[0].force > player[1].force) winner = 0;
                if(player[1].force > player[0].force) winner = 1;
                if(player[0].force == player[1].force) winner = 2;
            }
            if(winner!=2)
            {
                player[winner].money += player[0].rate + player[1].rate;
            }
            else
            {
                player[0].money += player[0].rate;
                player[1].money += player[1].rate;

            }
            player[0].rate = 0;
            player[1].rate = 0;

            for(int i=0;i<2;i++)
                switch(player[i].comb)
                {
                    case 0:
						if(Locale)
						{
							player[i].comb_name[0] = 'П'-bp;
							player[i].comb_name[1] = 'а'-bp;
							player[i].comb_name[2] = 'р'-ap;
							player[i].comb_name[3] = 'а'-bp;
							player[i].comb_name[4] = '\0';
						}
						else
							strcpy(player[i].comb_name, "One Pair\0");
                        break;

                    case 1:
						if(Locale)
						{
							player[i].comb_name[0] = 'Д'-bp;
							player[i].comb_name[1] = 'в'-bp;
							player[i].comb_name[2] = 'е'-bp;
							player[i].comb_name[3] = ' ';
							player[i].comb_name[4] = 'п'-bp;
							player[i].comb_name[5] = 'а'-bp;
							player[i].comb_name[6] = 'р'-ap;
							player[i].comb_name[7] = 'ы'-ap;
							player[i].comb_name[8] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Two Pair\0");
                        break;

                    case 2:
						if(Locale)
						{
							player[i].comb_name[0] = 'Т'-bp;
							player[i].comb_name[1] = 'р'-ap;
							player[i].comb_name[2] = 'о'-bp;
							player[i].comb_name[3] = 'й'-bp;
							player[i].comb_name[4] = 'к'-bp;
							player[i].comb_name[5] = 'а'-bp;
							player[i].comb_name[6] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Three of a Kind\0");
                        break;

                    case 3:
						if(Locale)
						{
							player[i].comb_name[0] = 'С'-bp;
							player[i].comb_name[1] = 'т'-ap;
							player[i].comb_name[2] = 'р'-ap;
							player[i].comb_name[3] = 'и'-bp;
							player[i].comb_name[4] = 'т'-ap;
							player[i].comb_name[5] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Straight\0");
                        break;

                    case 4:
						if(Locale)
						{
							player[i].comb_name[0] = 'Ф'-bp;
							player[i].comb_name[1] = 'у'-ap;
							player[i].comb_name[2] = 'л'-bp;
							player[i].comb_name[3] = 'л'-bp;
							player[i].comb_name[4] = ' ';
							player[i].comb_name[5] = 'Х'-bp;
							player[i].comb_name[6] = 'а'-bp;
							player[i].comb_name[7] = 'у'-ap;
							player[i].comb_name[8] = 'с'-ap;
							player[i].comb_name[9] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Full House\0");
                        break;

                    case 5:
						if(Locale)
						{
							player[i].comb_name[0] = 'К'-bp;
							player[i].comb_name[1] = 'а'-bp;
							player[i].comb_name[2] = 'р'-ap;
							player[i].comb_name[3] = 'е'-bp;
							player[i].comb_name[4] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Four of a Kind\0");
                        break;

                    case 6:
						if(Locale)
						{
							player[i].comb_name[0] = 'П'-bp;
							player[i].comb_name[1] = 'о'-bp;
							player[i].comb_name[2] = 'к'-bp;
							player[i].comb_name[3] = 'е'-bp;
							player[i].comb_name[4] = 'р'-ap;
							player[i].comb_name[5] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Poker\0");
                        break;

                    case -1:
						if(Locale)
						{
							player[i].comb_name[0] = 'П'-bp;
							player[i].comb_name[1] = 'у'-ap;
							player[i].comb_name[2] = 'с'-ap;
							player[i].comb_name[3] = 'т'-ap;
							player[i].comb_name[4] = 'о'-bp;
							player[i].comb_name[5] = '\0';
						}
						else
							strcpy(player[i].comb_name, "Pure\0");
                        break;
                }

                for(int i=0; i<cur_coins_num; i++)
                    delCoin(i);

                cur_coins_num = 0;

            break;

        case NAME_WINNER:
            break;
        }
    }
}
