using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private RectTransform treeBody;
        private int treeFocus, childPage, siblingPage;
        private int pendingKind=-1;
        private static readonly string[] RelativeNames={
            "Мать","Отец","Сын","Дочь","Брат","Сестра","Общая мать" };

        private RectTransform ceremony;
        private Text vows;
        private float ceremonyUntil;

        private void BuildCeremony()
        {
            ceremony=Panel(safeRoot,new Vector2(.31f,.732f),new Vector2(.69f,.852f));
            ceremony.GetComponent<Image>().color=new Color(.07f,.22f,.24f,.97f);
            var rings=Rect("Обручальные кольца",ceremony,new Vector2(.025f,.09f),new Vector2(.235f,.91f))
                .gameObject.AddComponent<WeddingRings>();
            rings.color=new Color(1f,.88f,.56f); rings.raycastTarget=false;
            vows=Label(ceremony,new Vector2(.245f,.04f),new Vector2(.985f,.96f),23,TextAnchor.MiddleCenter);
            vows.color=Color.white;
            ceremony.gameObject.SetActive(false);
            ceremony.SetAsFirstSibling();
        }

        private void UpdateCeremony()
        {
            bool wedding=home.Talking && home.Topic==SocialAction.Wedding && !actors[0].Moving && !actors[1].Moving;
            bool show=!SocialOpen && (!toolsVisible || measuringResident) && (wedding || Time.unscaledTime<ceremonyUntil);
            if (show!=ceremony.gameObject.activeSelf) ceremony.gameObject.SetActive(show);
            if (!show) return;
            vows.text=!wedding ? Names[0]+" и "+Names[1]+" теперь супруги!" :
                home.TalkMinutes<6 ? "Обмен клятвами · «Я выбираю тебя»" : "Обмен кольцами · «И я выбираю тебя»";
        }

        private void BuildFamilyPanel()
        {
            familyCard=Panel(socialPanel,new Vector2(.09f,.055f),new Vector2(.91f,.945f));
            var surface=familyCard.GetComponent<Image>();
            surface.color=new Color(.97f,.98f,.98f);
            surface.raycastTarget=true;
            Label(familyCard,new Vector2(.03f,.884f),new Vector2(.39f,.99f),30,TextAnchor.MiddleLeft).text="Семейное древо";
            LifeButton(familyCard,Names[0],.41f,.894f,.105f,.084f,()=>FocusRelative(0),out _);
            LifeButton(familyCard,Names[1],.525f,.894f,.105f,.084f,()=>FocusRelative(1),out _);
            LifeButton(familyCard,"К отношениям",.64f,.894f,.195f,.084f,OpenSocial,out _).image.color=Jade;
            LifeButton(familyCard,"К игре",.845f,.894f,.125f,.084f,CloseSocial,out _);
            familyCard.gameObject.SetActive(false);
        }

        private void OpenTree()
        {
            if (!SocialOpen || measuringResident) return;
            socialCard.gameObject.SetActive(false);
            familyCard.gameObject.SetActive(true);
            FocusRelative(home.Selected);
        }

        private void FocusRelative(int id)
        {
            if ((uint)id>=home.Tree.Count) return;
            treeFocus=id; childPage=siblingPage=0; pendingKind=-1;
            DrawTree();
        }

        private void Branch(float x,float y,float endX,float endY)
        {
            var line=Rect("Ветвь",treeBody,new Vector2(Mathf.Min(x,endX)-.0012f,Mathf.Min(y,endY)-.003f),
                new Vector2(Mathf.Max(x,endX)+.0012f,Mathf.Max(y,endY)+.003f));
            var ink=line.gameObject.AddComponent<Image>();
            ink.raycastTarget=false; ink.color=new Color(.45f,.65f,.64f);
        }

        private void RelativeNode(int id,string role,float x,float y,Color color)
        {
            string name=home.Tree[id].name;
            var button=LifeButton(treeBody,"Родственник "+id,x-.093f,y-.065f,.186f,.13f,
                ()=>FocusRelative(id),out var caption);
            caption.text=name+"\n"+role;
            button.image.color=color;
        }

        private void DrawTree()
        {
            if (treeBody!=null) { treeBody.gameObject.SetActive(false); Destroy(treeBody.gameObject); }
            treeBody=Rect("Ветви семьи",familyCard,Vector2.zero,new Vector2(1f,.88f));
            var tree=home.Tree;
            var root=tree[treeFocus];
            var kids=new List<int>();
            var sibs=new List<int>();
            for(int i=0;i<tree.Count;i++)
            {
                if(tree[i].HasParent(treeFocus)) kids.Add(i);
                if(tree.Siblings(i,treeFocus)) sibs.Add(i);
            }
            const float middle=.57f;
            if (root.first!=0)
            {
                Branch(middle,.61f,middle,.77f);
                if (root.second!=0)
                {
                    Branch(.44f,.77f,.70f,.77f);
                    Branch(.44f,.77f,.44f,.82f);
                    Branch(.70f,.77f,.70f,.82f);
                }
                RelativeNode(root.first-1,tree[root.first-1].female ? "Мать" : "Отец",root.second==0 ? middle : .44f,.865f,Ink);
                if (root.second!=0) RelativeNode(root.second-1,tree[root.second-1].female ? "Мать" : "Отец",.70f,.865f,Ink);
            }
            else Label(treeBody,new Vector2(.35f,.80f),new Vector2(.80f,.94f),20,TextAnchor.MiddleCenter).text="Родители не указаны";
            if (treeFocus<2 && (home.Bond.Couple || home.Bond.Divorces>0))
            {
                Branch(middle,.615f,.84f,.615f);
                RelativeNode(1-treeFocus,PairTitle(),.84f,.615f,home.Bond.Couple ? Rose : Ink);
            }
            RelativeNode(treeFocus,treeFocus<2 ? "В доме" : treeFocus==home.Baby.Child ? (home.Baby.Toddler ? "Малыш" : "Младенец") : "Вне участка",middle,.615f,Jade);
            Label(treeBody,new Vector2(.025f,.877f),new Vector2(.29f,.974f),21,TextAnchor.MiddleLeft).text="Братья и сёстры · "+sibs.Count;
            for(int i=0;i<3 && siblingPage*3+i<sibs.Count;i++)
            {
                int id=sibs[siblingPage*3+i];
                RelativeNode(id,tree[id].female ? "Сестра" : "Брат",.133f,.795f-i*.145f,Ink);
            }
            if(sibs.Count>3) LifeButton(treeBody,"Ещё",.04f,.335f,.186f,.085f,
                ()=> { siblingPage=(siblingPage+1)%((sibs.Count+2)/3); DrawTree(); },out _);
            int visible=Mathf.Min(3,kids.Count-childPage*3);
            if (visible>0) Branch(middle,.55f,middle,.49f);
            else Label(treeBody,new Vector2(.35f,.31f),new Vector2(.80f,.45f),20,TextAnchor.MiddleCenter).text="Дети не указаны";
            for(int i=0;i<visible;i++)
            {
                int id=kids[childPage*3+i];
                float x=middle+(i-(visible-1)*.5f)*.21f;
                Branch(middle,.49f,x,.49f); Branch(x,.49f,x,.425f);
                RelativeNode(id,tree[id].female ? "Дочь" : "Сын",x,.367f,Ink);
            }
            if(kids.Count>3) LifeButton(treeBody,"Ещё",.888f,.325f,.09f,.09f,
                ()=> { childPage=(childPage+1)%((kids.Count+2)/3); DrawTree(); },out _);
            var note=Label(treeBody,new Vector2(.03f,.165f),new Vector2(.97f,.286f),19,TextAnchor.MiddleLeft);
            if (pendingKind>=0)
            {
                note.text=RelativePrompt((RelativeKind)pendingKind);
                LifeButton(treeBody,"Подтвердить",.27f,.026f,.22f,.122f,ConfirmRelative,out _).image.color=Jade;
                LifeButton(treeBody,"Отмена",.51f,.026f,.22f,.122f,()=>FocusRelative(treeFocus),out _);
                return;
            }
            note.text=home.Baby.Born && treeFocus==home.Baby.Child ? (home.Baby.Toddler ? "Малыш живёт дома. Занятия доступны на игровом коврике." : "Младенец живёт дома. Уход доступен через кроватку.") :
                home.Baby.Expecting && tree.Count==FamilyTree.Limit-1 ? "Последнее место в древе зарезервировано для малыша." :
                home.Talking ? "Заверши разговор для изменения древа." :
                tree.Count>=FamilyTree.Limit ? "В древе 24 человека. Достигнут лимит этой версии." :
                "Добавить связь для "+root.name+"  ·  "+tree.Count+" из "+FamilyTree.Limit+
                (treeFocus<2 ? "  ·  Браков "+home.Bond.Weddings+"  ·  Разводов "+home.Bond.Divorces : "");
            for (int i=0;i<RelativeNames.Length;i++)
            {
                int choice=i;
                var btn=LifeButton(treeBody,"+ "+RelativeNames[i],.024f+i*.137f,.026f,.129f,.122f,
                    ()=>PickRelative(choice),out _);
                btn.image.color=i==6 ? Rose : Ink;
                btn.interactable=home.CanAddRelative(treeFocus,(RelativeKind)i);
            }
        }

        private string RelativePrompt(RelativeKind kind)
        {
            if (kind==RelativeKind.SharedParent)
                return Names[0]+" и "+Names[1]+" станут сестрой и братом. Романтика между ними закроется. Эту связь нельзя удалить.";
            if ((kind==RelativeKind.Son || kind==RelativeKind.Daughter) && treeFocus<2 && home.Bond.Married)
                return "Добавить общего ребёнка Алисы и Саши? Это запись вне участка. Для рождения малыша открой детскую.";
            if ((kind==RelativeKind.Sister || kind==RelativeKind.Brother) && home.Tree[treeFocus].first==0)
                return "Будут добавлены общий родитель и "+RelativeNames[(int)kind].ToLower()+" для "+home.Tree[treeFocus].name+".";
            return home.Tree[treeFocus].name+"  ·  "+RelativeNames[(int)kind]+". Добавить родственника вне участка?";
        }

        private void PickRelative(int choice)
        {
            if (!SocialOpen || !familyCard.gameObject.activeSelf || (uint)choice>=RelativeNames.Length ||
                !home.CanAddRelative(treeFocus,(RelativeKind)choice)) return;
            pendingKind=choice; DrawTree();
        }
        private void ConfirmRelative()
        {
            if (!SocialOpen || !familyCard.gameObject.activeSelf || pendingKind<0) return;
            var kind=(RelativeKind)pendingKind;
            if (home.AddRelative(treeFocus,kind)>=0)
            {
                lifeDirty=true;
                if (kind==RelativeKind.Son || kind==RelativeKind.Daughter) childPage=0;
            }
            pendingKind=-1; DrawTree();
        }
    }
}
