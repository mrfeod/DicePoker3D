#pragma once
//*******************************//
#include <tokamak.h>
//*******************************//
#include "pd_main.h"
//*******************************//
namespace pd_physic
{
    extern neRigidBody* pCube[CUBES_NUM];
    extern neRigidBody* pCoin[COINS_MAX];
    extern neAnimatedBody* pFloor;
    extern neAnimatedBody* pCandle;
//*******************************//
    void InitPhysics();
    void KillPhysics();
    void addCoin(int);
    void addDice(int);
    void delObj(neRigidBody**, int);
    void resetDices();
    void UpdateObjects();
}

