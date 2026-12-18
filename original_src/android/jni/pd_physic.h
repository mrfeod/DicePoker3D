#pragma once
//*******************************//
#include <tokamak.h>
//*******************************//
#include "pd_main.h"
//*******************************//
namespace pd_physic
{
    extern neSimulator* pSim;
    extern neRigidBody* pCube[CUBES_NUM];
    extern neRigidBody* pCoin[COINS_MAX];
    extern neAnimatedBody* pFloor;
    extern neAnimatedBody* pCandle;
//*******************************//
    void addCoin(int i);
    void delCoin(int i);
    void addDice(int i);
    void delDice(int i);
    void resetDices();
    void InitPhysics();
    void KillPhysics();
    void UpdateObjects();
}

