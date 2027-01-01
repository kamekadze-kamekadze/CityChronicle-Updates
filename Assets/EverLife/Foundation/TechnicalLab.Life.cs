using System;
using System.IO;
using UnityEngine;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private LifeSession life = new LifeSession(), playerLife;
        private LifeStore lifeStore;
        private bool jobWalking, lifeReady, saveBlocked, lifeDirty;
        private float nextLifeSave;
        private bool resumeWalk;
        private Vector2 walkGoal;
        private int actionMask, completedJobs, autoCompleted, autoImproved, routeFailures;
        private double jobStartNeed, lowestHealth;
        private int moodMask;
        private bool odorObserved, odorCleared;
        private static readonly string[] NeedNames = { "Сытость","Энергия","Гигиена","Туалет","Досуг","Общение" };
        private static readonly string[] Verb = { "Поесть","Поспать","Принять душ","В туалет","Отдохнуть","Позвонить","Флирт" };
        private static readonly string[] Item = { "Холодильник","Кровать","Душ","Унитаз","Диван","Диван" };
        private static readonly Vector2[] Approach = {
            new Vector2(-.75f,.5f), new Vector2(1.5f,3.25f), new Vector2(-.75f,3.25f),
            new Vector2(-.25f,3.5f), new Vector2(2.75f,-1.25f), new Vector2(2.75f,-1.25f) };
        private static readonly Bounds[] Fixture = {
            new Bounds(new Vector3(-1.62f,1.31f,.55f),new Vector3(.80f,1.8f,.86f)),
            new Bounds(new Vector3(3,.90f,3.66f),new Vector3(1.9f,1.15f,2.1f)),
            new Bounds(new Vector3(-1.47f,1.44f,4.1f),new Vector3(.82f,2.1f,1.14f)),
            new Bounds(new Vector3(-.4f,.78f,4.36f),new Vector3(.60f,.85f,.85f)),
            new Bounds(new Vector3(4.1f,.88f,-1.62f),new Vector3(2f,1.1f,1f)) };

        private void InitLife()
        {
            foreach (var dest in Approach)
                if (!navigation.TryRoute(Spawn,dest,routeScratch))
                    Debug.LogWarning("Unreachable action point " + dest);
            routeScratch.Clear();
            if (!Application.isEditor || !Application.isBatchMode)
                lifeStore=new LifeStore(Path.Combine(Application.persistentDataPath,"household"));
            nextLifeSave=Time.unscaledTime+45f;
            lifeReady=true;
            BuildLifeHud();
            ShowTools(false);
            if (lifeStore!=null && lifeStore.Exists) LoadLife();
            else SetStatus("Открой интерьер и коснись мебели или выбери потребность наверху.");
            RefreshLifeHud();
        }

        private void SaveLife(bool manual)
        {
            if (!lifeReady || lifeStore==null || measuringResident) return;
            if (saveBlocked) { if(manual) SetStatus("Запись отключена из-за повреждения слота."); return; }
            nextLifeSave=Time.unscaledTime+45f;
            if (!manual && !lifeDirty) return;
            if (!lifeStore.Save(life.Snapshot(residentPosition),out string error))
            { SetStatus("Не удалось сохранить. " + error); return; }
            lifeDirty=false;
            if (manual) SetStatus("Сохранены время, потребности и позиция.");
        }
        private void LoadLife()
        {
            if (!lifeReady || lifeStore==null || measuringResident) return;
            if (!lifeStore.Load(out LifeSnapshot data,out bool recovered))
            {
                saveBlocked=lifeStore.Exists;
                SetStatus(saveBlocked ? "Слот повреждён. Запись отключена для защиты данных." : "Ещё нет сохранения.");
                return;
            }
            saveBlocked=false;
            StopOrders();
            life=LifeSession.Restore(data);
            bool relocated=!navigation.IsWalkable(data.Position);
            residentPosition=relocated ? Spawn : data.Position;
            PositionResident(); SetResidentSelected(true);
            SetInterior(InHouse(residentPosition));
            lifeDirty=false;
            RefreshLifeHud();
            SetStatus(relocated ? "Загрузка у входа — старая клетка занята." :
                recovered ? "Восстановлена резервная копия." : "Игра загружена. Очередь очищена.");
        }
        private void ResetJobMotion()
        {
            jobWalking=false; residentRoute.Clear(); routeIndex=0;
            ClearPose();
        }

        private bool PlayerWalk(Vector2 destination)
        {
            if (life.Count!=0 && !life.IsAutomatic)
            { SetStatus("Для свободной ходьбы отмени действия в очереди."); return false; }
            // Validate first. An unreachable tap must not interrupt a valid action.
            if (!MoveResidentTo(destination))
            { SetStatus("Место недоступно. Выбери свободный участок."); return false; }
            jobWalking=false;
            life.ManualWalk();
            ClearPose();
            lifeDirty=true; RefreshLifeHud();
            return true;
        }

        private void StopOrders()
        {
            life.Clear(); ResetJobMotion();
        }
        private void CancelOrder(int index)
        {
            if (index<0 || index>=life.Count || measuringResident) return;
            if (index==0) ResetJobMotion();
            life.Cancel(index); lifeDirty=true;
            SetStatus(index==0 && life.Autonomy!=AutonomyLevel.Off
                ? "Отменено. Самостоятельные решения через 30 игровых минут." : "Действие отменено.");
            RefreshLifeHud();
        }
        private void Order(HomeAction action)
        {
            if (measuringResident) return;
            bool interrupt=life.IsAutomatic;
            if (!life.Add(action)) { SetStatus("В очереди уже шесть действий."); return; }
            if (interrupt) ResetJobMotion();
            SetResidentSelected(true);
            if (!inside) SetInterior(true);
            SetStatus(life.Speed==0 ? "Команда добавлена. Сними паузу для выполнения." : "Для отмены нажми на действие в очереди.");
            RefreshLifeHud();
        }
        private bool TryFurniture(Ray ray)
        {
            if (!inside || toolsVisible) return false;
            float nearest=float.MaxValue; int choice=-1;
            for(int i=0;i<Fixture.Length;i++)
                if(Fixture[i].IntersectRay(ray,out float d) && d<nearest)
                { nearest=d; choice=i; }
            if(choice<0) return false;
            OpenWheel(choice); return true;
        }
        private void ClearPose()
        {
            if (hips==null) return;
            leftArm.localRotation=rightArm.localRotation=Quaternion.identity;
            leftLeg.localRotation=rightLeg.localRotation=Quaternion.identity;
            hips.localRotation=Quaternion.identity; hips.localPosition=Vector3.zero;
            PositionResident();
        }
        private void PoseFor(int i)
        {
            Vector3 look=Fixture[Math.Min(i,4)].center-resident.position; look.y=0f;
            if (look.sqrMagnitude>.001f) resident.rotation=Quaternion.LookRotation(look);
            if (i==1)
            {
                // Visual pose only; the validated approach cell remains the navigation position.
                resident.position=new Vector3(3f,1.37f,2.74f);
                resident.rotation=Quaternion.identity;
                hips.localRotation=Quaternion.Euler(-90f,180f,0f);
                hips.localPosition=Vector3.zero;
            }
            else if (i==4 || i==5)
            {
                resident.position=new Vector3(4.1f,.15f,-1.5f);
                resident.rotation=Quaternion.identity;
                leftLeg.localRotation=rightLeg.localRotation=Quaternion.Euler(-80f,0,0);
                if(i==5) leftArm.localRotation=Quaternion.Euler(-140f,0,0);
            }
            else if(i==3)
            {
                resident.position=new Vector3(-.4f,.12f,4.22f);
                resident.rotation=Quaternion.Euler(0,180f,0);
                leftLeg.localRotation=rightLeg.localRotation=Quaternion.Euler(-80f,0,0);
            }
            else if (i==2)
            {
                resident.position=new Vector3(-1.47f,.67f,4.05f);
                resident.rotation=Quaternion.Euler(0,180f,0);
                leftArm.localRotation=rightArm.localRotation=Quaternion.Euler(-145f+Mathf.Sin(stride*2f)*15f,0,0);
            }
            else if (i==0)
                rightArm.localRotation=Quaternion.Euler(-95f+Mathf.Sin(stride*3f)*17f,0,0);
        }

        private void BeginLifeTrial()
        {
            playerLife=life;
            metadata.transform.parent.gameObject.SetActive(false);
            lifeTop.gameObject.SetActive(true);
            // Stress a temporary resident. Never prescribe an action or change the player's needs.
            life=LifeSession.Restore(new LifeSnapshot {
                schema=2, autonomy=(int)AutonomyLevel.Full, minutes=480,
                needs=new double[] {5,48,9,13,18,22}, x=Spawn.x, z=Spawn.y });
            life.SetSpeed(5);
            moodMask=1<<(int)life.Mood; lowestHealth=life.Health;
            odorObserved=life.Odor; odorCleared=false;
            jobWalking=false; actionMask=completedJobs=autoCompleted=autoImproved=routeFailures=0;
            ClearPose();
        }
        private void FinishLifeTrial()
        {
            metadata.transform.parent.gameObject.SetActive(toolsVisible);
            lifeTop.gameObject.SetActive(!toolsVisible);
            report.lifeActions=completedJobs; report.lifeMask=actionMask;
            report.autoCompleted=autoCompleted; report.autoImproved=autoImproved;
            report.routeFailures=routeFailures;
            report.moodMask=moodMask; report.lowestHealth=lowestHealth; report.finalHealth=life.Health;
            report.odorCleared=odorCleared;
            report.lifeMinutes=life.Minutes-480d;
            life=playerLife; playerLife=null; jobWalking=false;
            ClearPose();
            if (life.Using) PoseFor(LifeSession.NeedFor(life.Job(0)));
            RefreshLifeHud();
        }
        private void TickLife(float dt,bool locked)
        {
            if (!lifeReady || (locked && !measuringResident)) return;
            if(life.Speed!=0)
            {
                bool canPlan=measuringResident || (!toolsVisible && !wheel.gameObject.activeSelf);
                bool planned=canPlan && routeIndex>=residentRoute.Count && life.TryPlan();
                if (planned && !measuringResident)
                {
                    int need=(int)life.Job(0);
                    SetStatus($"Житель выбрал «{Verb[need]}» — {NeedNames[need]} {life.Need(need):F0}%.");
                    RefreshLifeHud();
                }
                if(life.Count>0 && !life.Using && !jobWalking)
                {
                    int k=LifeSession.NeedFor(life.Job(0));
                    if (MoveResidentTo(Approach[k])) jobWalking=true;
                    else { routeFailures++; life.RouteFailed(); SetStatus("Нет пути к предмету. Повтор через 30 игровых минут."); }
                }
                float seconds=Mathf.Min(dt,.25f);
                int speed=life.EffectiveSpeed;
                for(int s=0;s<speed;s++) TickResident(seconds);
                if(jobWalking && routeIndex>=residentRoute.Count)
                {
                    jobWalking=false;
                    int k=LifeSession.NeedFor(life.Job(0));
                    if ((residentPosition-Approach[k]).sqrMagnitude<.00001f)
                    {
                        life.Arrive(); jobStartNeed=life.Need(k);
                        int job=(int)life.Job(0);
                        if (!measuringResident) SetStatus((life.IsAutomatic ? "Авто · "+NeedNames[k]+" "+jobStartNeed.ToString("F0")+"% · " : "")+Verb[job]+" · "+LifeSession.Durations[job]+" мин.");
                    }
                    else { routeFailures++; life.RouteFailed(); SetStatus("Подход к предмету прерван."); }
                }
                int verb=life.Using ? (int)life.Job(0) : -1;
                int current=life.Using ? LifeSession.NeedFor(life.Job(0)) : -1;
                if(current>=0) PoseFor(current);
                bool automatic=life.IsAutomatic;
                var before=life.Mood;
                bool finished=life.Advance(seconds,routeIndex<residentRoute.Count);
                if (measuringResident)
                {
                    moodMask|=1<<(int)life.Mood;
                    lowestHealth=Math.Min(lowestHealth,life.Health);
                    odorObserved|=life.Odor;
                    if (odorObserved && !life.Odor) odorCleared=true;
                }
                if (finished)
                {
                    if (measuringResident)
                    {
                        completedJobs++;
                        if(automatic) autoCompleted++;
                        if(life.Need(current)>jobStartNeed)
                        {
                            actionMask|=1<<current;
                            if(automatic) autoImproved|=1<<current;
                        }
                    }
                    else SetStatus("Готово — "+Verb[verb]+".");
                    ClearPose();
                }
                if (!measuringResident)
                {
                    lifeDirty=true;
                    if (before!=life.Mood && !toolsVisible && life.Mood!=Emotion.Calm) ExplainMood();
                }
            }
            if (!measuringResident && lifeStore!=null && !saveBlocked && Time.unscaledTime>=nextLifeSave) SaveLife(false);
            if (Time.unscaledTime>=nextLifeHud) RefreshLifeHud();
        }
    }
}
