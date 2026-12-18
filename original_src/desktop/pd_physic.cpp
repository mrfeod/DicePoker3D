#include "pd_physic.h"
#include "pd_logic.h"

using namespace pd_main;
using namespace pd_logic;

namespace pd_physic
{

    neSimulator* pSim = NULL;
    neRigidBody* pCube[CUBES_NUM] = {NULL,NULL,NULL,NULL,NULL};
    neRigidBody* pCoin[COINS_MAX];
    neAnimatedBody* pFloor = NULL;
    neAnimatedBody* pCandle  = NULL;

    void addDice(int i)
    {
        neGeometry *geom;
        neV3 boxSize1;
        neV3 pos;
        neT3 rotMatrix;
        neV3 rot;
        f32 mass;
        neV3 force_1;

        force_1.Set(0.0f, 0.0f, (float)(rand()%300)/100.0);
        pCube[i] = pSim->CreateRigidBody();
        geom = pCube[i]->AddGeometry();
        boxSize1.Set(CUBES_SIZE, CUBES_SIZE, CUBES_SIZE);
        geom->SetBoxSize(boxSize1[0], boxSize1[1], boxSize1[2]);
        pSim->SetMaterial(geom->GetMaterialIndex(),0.5f,0.7f);
        pCube[i]->UpdateBoundingInfo();
        mass = 2.0f;
        pCube[i]->SetInertiaTensor(neBoxInertiaTensor(boxSize1[0],boxSize1[1],boxSize1[2],mass));
        pCube[i]->SetMass(mass);
        pos.Set((float)(rand()%100) / 50, 4.0f + i * CUBES_SIZE*1.6, (float)(rand()%100) / 50);
        pCube[i]->SetPos(pos);
        rot.Set(rand()%100, rand()%100, rand()%100);
        rotMatrix.rot.RotateXYZ( rot );
        pCube[i]->SetRotation(rotMatrix.rot);
        pCube[i]->SetAngularDamping(0.01f);
        pCube[i]->SetVelocity(force_1);
    }

    void addCoin(int i)
    {
        neGeometry *geom;
        neV3 boxSize1;
        neV3 pos;
        neT3 rotMatrix;
        neV3 rot;
        f32 mass;

        pCoin[i] = pSim->CreateRigidBody();
        geom = pCoin[i]->AddGeometry();
        boxSize1.Set(2.0, 0.199, 2.0);
        geom->SetBoxSize(boxSize1[0], boxSize1[1], boxSize1[2]);
        pSim->SetMaterial(geom->GetMaterialIndex(),0.4f,0.3f);
        pCoin[i]->UpdateBoundingInfo();
        mass = 3.0f;
        pCoin[i]->SetInertiaTensor(neBoxInertiaTensor(boxSize1[0],boxSize1[1],boxSize1[2],mass));
        pCoin[i]->SetMass(mass);
        pos.Set( -7.0f + (float)(rand()%100) / 50, 4.0f + (float)(rand()%100)/50*i, -7.0f + (float)(rand()%100) / 50);
        pCoin[i]->SetPos(pos);
        pCoin[i]->SetAngularDamping(0.01f);
    }

    void delObj(neRigidBody** obj, int i)
    {
        pSim->FreeRigidBody(obj[i]);
    }

    void  InitPhysics()
    {
        neGeometry *geom;
        neV3 boxSize1;
        neV3 gravity;
        neV3 force_1;
        neV3 pos;

        neSimulatorSizeInfo sizeInfo;

        sizeInfo.rigidBodiesCount = RATE_MAX*2+CUBES_NUM*2 + CUBES_NUM;
        sizeInfo.animatedBodiesCount = 2;
        s32 totalBody = sizeInfo.rigidBodiesCount + sizeInfo.animatedBodiesCount;
        sizeInfo.geometriesCount = totalBody;
        sizeInfo.overlappedPairsCount = totalBody + totalBody * (totalBody - 1) / 2;
        sizeInfo.rigidParticleCount = 0;
        sizeInfo.constraintsCount = 0;
        sizeInfo.terrainNodesStartCount = 0;

        gravity.Set(0.0f, -9.78f, 0.0f);
        force_1.Set(0.0f, 0.0f, (float)(rand()%300)/100.0);

        pSim = neSimulator::CreateSimulator(sizeInfo, NULL, &gravity);

        pCandle = pSim->CreateAnimatedBody();
        geom = pCandle->AddGeometry();
        geom->SetCylinder(1.05f, 4.0f);
        pCandle->UpdateBoundingInfo();
        pos.Set(3.0f,2.0f,-4.0f);
        pCandle->SetPos(pos);

        pFloor = pSim->CreateAnimatedBody();
        geom = pFloor->AddGeometry();
        boxSize1.Set(FLOOR_SIZE, FLOOR_H, FLOOR_SIZE);
        geom->SetBoxSize(boxSize1[0],boxSize1[1],boxSize1[2]);
        pFloor->UpdateBoundingInfo();
        pos.Set(0.0f, -0.5f, 5.0f);
        pFloor->SetPos(pos);
    }

    void UpdateObjects()
    {
        static float oldElapsed;
        float newElapsed = elapsedTime;
        if (oldElapsed != 0.0f)
        {
            if (newElapsed < 0.8f * oldElapsed)
                newElapsed = 0.8f * oldElapsed;
            if (newElapsed > 1.2f * oldElapsed)
                newElapsed = 1.2f * oldElapsed;
            if (newElapsed > 1.0f/45.0f)
                newElapsed = 1.0f/45.0f;
        }
        oldElapsed = newElapsed;

    // for(int i=0; i<250; i++)
        //pSim->Advance(newElapsed/250.0f);
        pSim->Advance(newElapsed);
        //pSim->Advance(1.0/60.0);
        //pSim->Advance(1.0/60.0);
        //pSim->Advance(1.0/60.0);
    }

    void KillPhysics()
    {
        if (pSim)
        {
            neSimulator::DestroySimulator(pSim);
            pSim = NULL;
        }
    }

    void resetDices()
    {
        for(int i=0; i<CUBES_NUM; i++)
            if(pCube[i])
            {
                delObj(pCube,i);
                pCube[i] = NULL;
            }

        for(int i=0; i<cur_dices_num; i++)
            addDice(i);
    }

}
