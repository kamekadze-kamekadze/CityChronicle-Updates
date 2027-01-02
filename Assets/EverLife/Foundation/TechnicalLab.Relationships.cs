using UnityEngine;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private RectTransform socialPanel, socialCard, familyCard;
        private Text socialHeader, socialHint;
        private readonly Text[] direction=new Text[2], scoreText=new Text[4];
        private readonly Image[] scoreFill=new Image[4];
        private readonly Button[] meetingButtons=new Button[12];
        private static readonly string[] Topics={
            "Поговорить","Подбодрить","Пошутить","Флиртовать",
            "Поссориться","Помириться","Стать парой","Расстаться",
            "Предложение","Отмена помолвки","Свадьба","Развод" };
        private static readonly string[] Replies={
            "«Хорошо, что мы поговорили».","«Спасибо, мне уже легче».",
            "«Давно я так не смеялся!»","«Мне тоже приятно быть рядом».",
            "«Мне обидно. Давай остынем».","«Давай начнём сначала».",
            "«Да, я хочу быть с тобой».","«Мне нужно время».",
            "«Да! Давай поженимся».","«Давай пока останемся парой».",
            "«Обещаю быть рядом».","«Давай сохраним хорошие воспоминания»." };
        private static readonly Color Rose=new Color(.65f,.20f,.37f);
        private bool SocialOpen => socialPanel!=null && socialPanel.gameObject.activeSelf;

        private void BuildSocialPanel()
        {
            socialPanel=Rect("Общение дома",safeRoot,Vector2.zero,Vector2.one);
            var shade=socialPanel.gameObject.AddComponent<Image>();
            shade.color=new Color(.025f,.09f,.12f,.58f);
            var dismiss=socialPanel.gameObject.AddComponent<Button>();
            dismiss.targetGraphic=shade;
            dismiss.transition=Selectable.Transition.None;
            dismiss.onClick.AddListener(CloseSocial);
            socialCard=Panel(socialPanel,new Vector2(.14f,.085f),new Vector2(.86f,.915f));
            var card=socialCard;
            card.GetComponent<Image>().raycastTarget=true;
            card.GetComponent<Image>().color=new Color(.97f,.98f,.98f);
            socialHeader=Label(card,new Vector2(.035f,.845f),new Vector2(.605f,.98f),31,TextAnchor.MiddleLeft);
            LifeButton(card,"Семейное древо",.615f,.86f,.184f,.105f,OpenTree,out _).image.color=Jade;
            LifeButton(card,"К игре",.81f,.86f,.16f,.105f,CloseSocial,out _);
            for (int i=0;i<2;i++)
            {
                float x=.03f+.48f*i;
                var side=Panel(card,new Vector2(x,.515f),new Vector2(x+.46f,.827f));
                side.GetComponent<Image>().color=new Color(.88f,.93f,.93f);
                direction[i]=Label(side,new Vector2(.05f,.68f),new Vector2(.96f,.99f),23,TextAnchor.MiddleLeft);
                for (int j=0;j<2;j++)
                {
                    int k=2*i+j;
                    float y=.37f-.31f*j;
                    scoreText[k]=Label(side,new Vector2(.05f,y+.077f),new Vector2(.95f,y+.30f),19,TextAnchor.MiddleLeft);
                    var track=Rect("Шкала отношений",side,new Vector2(.05f,y),new Vector2(.95f,y+.068f));
                    track.gameObject.AddComponent<Image>().color=new Color(.73f,.81f,.82f);
                    scoreFill[k]=Rect("Значение",track,Vector2.zero,Vector2.one).gameObject.AddComponent<Image>();
                    Rect("Ноль",track,new Vector2(.498f,0),new Vector2(.502f,1)).gameObject.AddComponent<Image>().color=Ink;
                }
            }
            socialHint=Label(card,new Vector2(.03f,.392f),new Vector2(.97f,.515f),20,TextAnchor.MiddleLeft);
            for (int i=0;i<Topics.Length;i++)
            {
                int choice=i;
                var btn=LifeButton(card,Topics[i],.03f+.238f*(i%4),.27f-.12f*(i/4),.226f,.105f,
                    ()=>ChooseMeeting(choice),out _);
                btn.image.color=i==3 || i==6 || i==8 || i==10 ? Rose : i==4 || i==7 || i==9 || i==11 ? new Color(.61f,.28f,.15f) : Jade;
                var colors=btn.colors;
                colors.disabledColor=new Color(.48f,.54f,.56f,.6f);
                btn.colors=colors;
                meetingButtons[i]=btn;
            }
            BuildFamilyPanel();
            BuildCeremony();
            socialPanel.gameObject.SetActive(false);
        }

        private string PairTitle()
        {
            var b=home.Bond;
            if (b.Relatives) return home.Tree.Siblings(0,1) ? "Брат и сестра" : "Родственники";
            if (b.Married) return "В браке";
            if (b.Engaged) return "Помолвлены";
            if (b.Couple) return "Пара";
            if (b.Divorces>0) return "Бывшие супруги";
            return Mathf.Min(b.Friendship(0),b.Friendship(1))>=25 ? "Друзья" : "Знакомые";
        }

        private void OpenSocial()
        {
            if (toolsVisible || measuringResident || wheel.gameObject.activeSelf) return;
            if (nurseryCard!=null) nurseryCard.gameObject.SetActive(false);
            var bond=home.Bond;
            familyCard.gameObject.SetActive(false);
            socialCard.gameObject.SetActive(true);
            string state=PairTitle();
            socialHeader.text="Отношения  ·  "+state+(bond.Conflict ? "  ·  В ссоре" : "");
            bool busy=home.Talking || home.Baby.Parent>=0;
            for (int i=0;i<2;i++)
            {
                busy|=(home[i].Count>0 && !home[i].IsAutomatic) || (actors[i].Moving && !actors[i].jobWalking);
                direction[i].text=Names[i]+" → "+Names[1-i]+(i!=home.Selected ? "" : home.Tree[i].female ? "   ·   Выбрана" : "   ·   Выбран");
                direction[i].color=i==home.Selected ? Jade : Ink;
                for (int j=0;j<2;j++)
                {
                    int k=2*i+j;
                    int value=j==0 ? bond.Friendship(i) : bond.Romance(i);
                    scoreText[k].text=(j==0 ? "Дружба    " : "Симпатия    ")+value.ToString("+0;-0;0");
                    var fill=scoreFill[k];
                    float end=.5f+value*.005f;
                    fill.rectTransform.anchorMin=new Vector2(Mathf.Min(.5f,end),0);
                    fill.rectTransform.anchorMax=new Vector2(Mathf.Max(.5f,end),1);
                    fill.color=value<0 ? new Color(.78f,.32f,.11f) : j==0 ? Jade : Rose;
                }
            }
            for (int i=0;i<meetingButtons.Length;i++)
                meetingButtons[i].interactable=!busy && bond.Available((SocialAction)i);
            socialHint.text=busy ? "Заверши или отмени встречу, уход за малышом, команду или прогулку." :
                bond.Conflict ? "В ссоре. Для примирения выбери «Помириться»." :
                bond.Relatives ? "Родственникам доступны дружеские действия. Романтика между ними закрыта." :
                bond.Married ? "В браке. После развода общие дети останутся в древе обоих родителей." :
                bond.Engaged ? "Выбери свадьбу для обмена кольцами. Отмена помолвки сохранит пару." :
                bond.Couple ? "Для помолвки нужно от 20 дружбы и от 30 симпатии у обоих. Выбери «Предложение»." :
                Names[home.Selected]+" начнёт встречу · 12 мин. Для флирта нужна дружба собеседника от 15 и подходящее настроение."+
                " Для пары нужна симпатия от 20 у обоих.";
            socialPanel.gameObject.SetActive(true);
            BlockGesture();
        }

        private void CloseSocial()
        {
            socialPanel.gameObject.SetActive(false);
            BlockGesture();
        }

        private void ChooseMeeting(int index)
        {
            if (!SocialOpen || (uint)index>=Topics.Length || !meetingButtons[index].interactable) return;
            CloseSocial();
            AskForMeeting((SocialAction)index);
        }

        private void ShowReply()
        {
            int listener=1-home.Speaker;
            string line=home.Topic==SocialAction.Joke && home.Tree[listener].female
                ? "«Давно я так не смеялась!»" : Replies[(int)home.Topic];
            if (home.Bond.LastRefused)
                line=home.Topic==SocialAction.Propose ? "«Давай узнаем друг друга лучше»." :
                    home.Topic==SocialAction.Couple ? "«Давай пока не будем спешить»." :
                    home.Bond.Friendship(listener)<Relationships.FlirtThreshold ? "«Хочу узнать тебя получше»." :
                    "«Сейчас не лучший момент».";
            else if (home.Topic==SocialAction.Chat && home.Bond.Conflict)
                line=home.Tree[home.Speaker].female ? "«Спасибо, что выслушала. Но я ещё помню ссору»." :
                    "«Спасибо, что выслушал. Но я ещё помню ссору».";
            SetStatus(Names[listener]+"  "+line+"  Дружба "+home.Bond.Friendship(listener)+
                "  ·  Симпатия "+home.Bond.Romance(listener));
        }
    }
}
