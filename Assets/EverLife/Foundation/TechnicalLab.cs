using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using UnityEngine;
using UnityEngine.Events;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem.UI;
using UnityEngine.Profiling;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    [DisallowMultipleComponent]
    public sealed partial class TechnicalLab : MonoBehaviour
    {
        [SerializeField] private Material baseMaterial;
        private const int TargetFps = 60;
        private readonly FrameCapture capture = new FrameCapture();
        private readonly List<Button> lockedDuringRun = new List<Button>();
        private readonly List<Material> materials = new List<Material>();
        private TestStateStore store;
        private int value;
        private bool dirty;
        private bool extended;
        private int duration = 90;
        private string revision;
        private Transform marker;
        private RectTransform safeRoot;
        private Rect lastSafeArea;
        private int lastWidth, lastHeight;
        private Font font;
        private Text metadata, state, status, live, modeLabel, durationLabel;
        private Button stopButton, exportButton;
        private float nextHud;
        private RunReport report;

        [Serializable]
        private sealed class Configuration
        {
            public string graphicsApi, gpu, quality, renderPipeline, colorSpace, workload;
            public int geometryTriangles, materialBatches;
            public int width, height, targetFps, msaa, vSync;
            public double refreshHz;
            public float renderScale, shadowDistance;
            public bool hdr, mainLightShadows, dynamicResolution;
        }

        [Serializable]
        private sealed class RunReport
        {
            public string runId, sourceRevision, buildGuid, appVersion, unityVersion, android, device;
            public string startUtc, endUtc, mode, result, measurementSource, limitations;
            public int requestedSeconds;
            public string suiteId;
            public int suiteStep;
            public Configuration start, end;
            public FrameSummary summary;
            public float residentDistance;
            public int residentArrivals, lifeActions, lifeMask;
            public int socialMask, socialRefusals, friendshipA, friendshipB, romanceA, romanceB;
            public bool conflictResolved;
            public int weddings, divorces, familyCount;
            public int births, careCount, careMask, birthdays, walking, building;
            public bool toddlerRestored, stepsObserved, blocksObserved;
            public bool pregnancyPassed, nurseryRestored, sleepRecovered;
            public bool engagementPassed, marriagePassed, familyRestored, kinshipGuard;
            public double lifeMinutes, clockDrift;
            public float secondDistance;
            public int secondArrivals, secondCompleted, secondImproved, reservationWaits, handoffs, conversations, memberSwitches;
            public int autoCompleted, autoImproved, routeFailures, moodMask;
            public double lowestHealth, finalHealth;
            public bool odorCleared;
        }

        private void Awake()
        {
            int mobile = Array.IndexOf(QualitySettings.names, "Mobile");
            if (mobile >= 0) QualitySettings.SetQualityLevel(mobile, true);
            QualitySettings.vSyncCount = 0;
            Application.targetFrameRate = TargetFps;
            Application.runInBackground = false;
            Screen.sleepTimeout = SleepTimeout.NeverSleep;
            var stamp = Resources.Load<TextAsset>("EverLifeBuildId");
            revision = stamp == null ? "unverified-local" : stamp.text.Trim();

            store = new TestStateStore(Path.Combine(Application.persistentDataPath, "foundation"));
            CreateWorld();
            CreateUi();
            RefreshMetadata();
            if (residentialBenchmark)
            {
                UnityEngine.InputSystem.EnhancedTouch.EnhancedTouchSupport.Enable();
                touchEnabled = true;
                InitLife();
            }
            else if (store.HasData) Load();
            else SetStatus("Новый технический слот. Сохранение ещё не создано.");
            RefreshValue();
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
            TryBeginAutomation();
#endif
        }

        private void CreateWorld()
        {
            var camera = Camera.main;
            if (camera == null) throw new InvalidOperationException("TechnicalLab requires its template camera.");
            if (residentialBenchmark)
            {
                if (baseMaterial == null) throw new InvalidOperationException("Residential URP material missing.");
                camera.GetUniversalAdditionalCameraData().renderPostProcessing = false;
                CreateResidentialWorld(camera);
                return;
            }
            camera.transform.position = new Vector3(8f, 10f, -12f);
            camera.transform.LookAt(new Vector3(0f, 0.5f, 0f));
            camera.orthographic = true;
            camera.orthographicSize = 6.2f;
            camera.nearClipPlane = 0.1f;
            camera.farClipPlane = 80f;
            camera.clearFlags = CameraClearFlags.SolidColor;
            camera.backgroundColor = new Color(0.74f, 0.82f, 0.87f);
            camera.allowDynamicResolution = false;
            camera.GetUniversalAdditionalCameraData().renderPostProcessing = false;

            var root = new GameObject("Foundation Geometry").transform;
            root.SetParent(transform, false);
            Material source = baseMaterial;
            if (source == null)
                throw new InvalidOperationException("TechnicalLab serialized URP material is missing.");
            Material ground = ColoredMaterial(source, new Color(0.66f, 0.71f, 0.67f));
            Material stone = ColoredMaterial(source, new Color(0.82f, 0.79f, 0.71f));
            Material slate = ColoredMaterial(source, new Color(0.39f, 0.48f, 0.56f));
            Material accent = ColoredMaterial(source, new Color(0.12f, 0.58f, 0.54f));

            Primitive(root, PrimitiveType.Plane, "Ground", Vector3.zero, new Vector3(1.4f, 1, 1.2f), ground);
            Primitive(root, PrimitiveType.Cube, "Block A", new Vector3(-3, 0.75f, 1), new Vector3(2, 1.5f, 2), stone);
            Primitive(root, PrimitiveType.Cube, "Block B", new Vector3(2, 1.25f, 2), new Vector3(2, 2.5f, 2), slate);
            Primitive(root, PrimitiveType.Cylinder, "Column", new Vector3(0, 0.75f, -2), new Vector3(1, 0.75f, 1), stone);
            marker = Primitive(root, PrimitiveType.Sphere, "Motion Marker", new Vector3(2.8f, 0.4f, 0),
                Vector3.one * 0.7f, accent);
        }

        private Material ColoredMaterial(Material source, Color color)
        {
            var material = new Material(source) { color = color };
            materials.Add(material);
            return material;
        }

        private static Transform Primitive(Transform parent, PrimitiveType type, string name, Vector3 pos,
            Vector3 scale, Material material)
        {
            var obj = GameObject.CreatePrimitive(type);
            obj.name = name;
            obj.transform.SetParent(parent, false);
            obj.transform.localPosition = pos;
            obj.transform.localScale = scale;
            obj.GetComponent<Renderer>().sharedMaterial = material;
            var collider = obj.GetComponent<Collider>();
            if (collider != null) collider.enabled = false;
            return obj.transform;
        }

        private void CreateUi()
        {
            font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            var obj = new GameObject("Technical Lab UI", typeof(RectTransform), typeof(Canvas),
                typeof(CanvasScaler), typeof(GraphicRaycaster));
            obj.transform.SetParent(transform, false);
            var canvas = obj.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = obj.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1280, 720);
            scaler.matchWidthOrHeight = 0.5f;
            safeRoot = Rect("Safe Area", obj.transform, Vector2.zero, Vector2.one);
            UpdateSafeArea();

            var top = Panel(safeRoot, new Vector2(0.015f, residentialBenchmark ? 0.875f : 0.82f), new Vector2(0.985f, 0.985f));
            metadata = Label(top, new Vector2(0.02f, 0.4f), new Vector2(0.98f, 0.98f), 24, TextAnchor.MiddleLeft);
            state = Label(top, new Vector2(0.02f, 0.03f), new Vector2(0.98f, 0.4f), 24, TextAnchor.MiddleLeft);

            var bottom = Panel(safeRoot, new Vector2(0.015f, 0.015f), new Vector2(0.985f, residentialBenchmark ? 0.225f : 0.28f));
            status = Label(bottom, new Vector2(0.02f, 0.66f), new Vector2(0.98f, 0.99f), 21, TextAnchor.MiddleLeft);
            float w = 0.96f / 4f;
            if (residentialBenchmark)
            {
                AddControl(bottom, "Поворот", 0, 0, w, RotateLot, out _);
                AddControl(bottom, "Интерьер", 1, 0, w, ToggleInterior, out interiorLabel);
                AddControl(bottom, "Сброс камеры", 2, 0, w, ResetLot, out _);
            }
            else
            {
                AddControl(bottom, "Изменить значение", 0, 0, w, ChangeValue, out _);
                AddControl(bottom, "Сохранить", 1, 0, w, Save, out _);
                AddControl(bottom, "Загрузить", 2, 0, w, Load, out _);
            }
            AddControl(bottom, "Диагностика: A", 3, 0, w, ToggleMode, out modeLabel);
            AddControl(bottom, "90 секунд", 0, 1, w, ToggleDuration, out durationLabel);
            AddControl(bottom, "Начать тест", 1, 1, w, StartCapture, out _);
            stopButton = AddControl(bottom, "Остановить", 2, 1, w, () => FinishCapture("manual_stop"), out _);
            exportButton = AddControl(bottom, "Экспорт отчёта", 3, 1, w, Export, out _);
            lockedDuringRun.Remove(stopButton);
            lockedDuringRun.Remove(exportButton);
            stopButton.interactable = false;
            exportButton.interactable = false;

            var livePanel = Panel(safeRoot, new Vector2(0.67f, 0.64f), new Vector2(0.985f, 0.805f));
            live = Label(livePanel, new Vector2(0.04f, 0.06f), new Vector2(0.96f, 0.94f), 20, TextAnchor.MiddleLeft);
            live.transform.parent.gameObject.SetActive(false);

            if (EventSystem.current == null)
            {
                var events = new GameObject("Technical Lab Input", typeof(EventSystem),
                    typeof(InputSystemUIInputModule));
                events.transform.SetParent(transform, false);
                events.GetComponent<InputSystemUIInputModule>().AssignDefaultActions();
            }
        }

        private Button AddControl(Transform parent, string title, int col, int row, float width,
            UnityAction action, out Text label)
        {
            float x = 0.02f + col * width;
            float y = row == 0 ? 0.36f : 0.035f;
            var rect = Rect(title, parent, new Vector2(x, y), new Vector2(x + width - 0.01f, y + 0.29f));
            var image = rect.gameObject.AddComponent<Image>();
            image.color = new Color(0.16f, 0.31f, 0.35f);
            var button = rect.gameObject.AddComponent<Button>();
            button.targetGraphic = image;
            button.onClick.AddListener(action);
            label = Label(rect, new Vector2(0.015f, 0.05f), new Vector2(0.985f, 0.95f), 23, TextAnchor.MiddleCenter);
            label.color = Color.white;
            label.text = title;
            lockedDuringRun.Add(button);
            return button;
        }

        private static RectTransform Rect(string name, Transform parent, Vector2 min, Vector2 max)
        {
            var t = new GameObject(name, typeof(RectTransform)).GetComponent<RectTransform>();
            t.SetParent(parent, false);
            t.anchorMin = min;
            t.anchorMax = max;
            t.offsetMin = Vector2.zero;
            t.offsetMax = Vector2.zero;
            return t;
        }

        private static RectTransform Panel(Transform parent, Vector2 min, Vector2 max)
        {
            var rect = Rect("Panel", parent, min, max);
            var image = rect.gameObject.AddComponent<Image>();
            image.color = new Color(0.97f, 0.98f, 0.98f, 0.95f);
            image.raycastTarget = false;
            return rect;
        }

        private Text Label(Transform parent, Vector2 min, Vector2 max, int size, TextAnchor align)
        {
            var rect = Rect("Text", parent, min, max);
            var text = rect.gameObject.AddComponent<Text>();
            text.font = font;
            text.fontSize = size;
            text.alignment = align;
            text.color = new Color(0.08f, 0.17f, 0.20f);
            text.raycastTarget = false;
            text.resizeTextForBestFit = true;
            text.resizeTextMinSize = 14;
            text.resizeTextMaxSize = size;
            return text;
        }

        private void UpdateSafeArea()
        {
            Rect area = Screen.safeArea;
            int w = Screen.width, h = Screen.height;
            if (w <= 0 || h <= 0) return;
            if (w == lastWidth && h == lastHeight && area == lastSafeArea) return;
            lastWidth = w;
            lastHeight = h;
            lastSafeArea = area;
            safeRoot.anchorMin = new Vector2(area.xMin / w, area.yMin / h);
            safeRoot.anchorMax = new Vector2(area.xMax / w, area.yMax / h);
        }

        private void Update()
        {
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
            TickAutomation();
#endif
            if (Screen.width != lastWidth || Screen.height != lastHeight || Screen.safeArea != lastSafeArea)
            {
                UpdateSafeArea();
                if (capture.Running) FinishCapture("screen_configuration_changed");
                RefreshMetadata();
            }

            if (residentialBenchmark)
            {
                bool locked = capture.Running;
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
                locked |= suite != null;
#endif
                TickLotGesture(locked || SocialOpen || (wheel!=null && wheel.gameObject.activeSelf));
                TickLife(Time.unscaledDeltaTime,locked);
            }
            if (capture.Running)
            {
                capture.Sample(Time.unscaledDeltaTime);
                double t = capture.Seconds;
                AnimateWorkload(t);
                if (!capture.Running) FinishCapture(capture.Result);
                else if (extended && Time.unscaledTime >= nextHud)
                {
                    nextHud = Time.unscaledTime + 1f;
                    double fps = t > 0 ? capture.Count / t : 0;
                    float allocatedMiB = Profiler.GetTotalAllocatedMemoryLong() / 1048576f;
                    live.text = $"B | {t:F0} c / {duration} c\n{fps:F1} FPS (среднее)\nUnity alloc: {allocatedMiB:F0} МиБ";
                }
            }
        }

        private void ChangeValue()
        {
            if (value == int.MaxValue) { SetStatus("Достигнут предел тестового значения."); return; }
            value++;
            dirty = true;
            RefreshValue();
            SetStatus("Значение изменено; ещё не сохранено.");
        }

        private void Save()
        {
            if (store.Save(value, out string error))
            {
                dirty = false;
                RefreshValue();
                SetStatus("Сохранение подтверждено.");
            }
            else SetStatus("Ошибка сохранения: " + error);
        }

        private void Load()
        {
            if (store.Load(out int loaded, out bool recovered, out string error))
            {
                value = loaded;
                dirty = false;
                RefreshValue();
                SetStatus(recovered ? "Основной файл повреждён; загружена резервная копия." : "Загрузка подтверждена.");
            }
            else SetStatus("Ошибка загрузки: " + error);
        }

        private void RefreshValue() => state.text = residentialBenchmark ? $"Участок 24 × 20 м | {lotTriangles:N0} треуг. всего | {lotBatches} пакетов" : $"Тестовое значение: {value}" + (dirty ? " *" : "");
        private void SetStatus(string message)
        {
            status.text=message;
            if (feedback!=null) feedback.text=message;
        }

        private void ToggleMode()
        {
            extended = !extended;
            modeLabel.text = extended ? "Диагностика: B" : "Диагностика: A";
            SetStatus(extended ? "B: дополнительный HUD и опрос памяти Unity." : "A: только буфер кадров.");
        }

        private void ToggleDuration()
        {
            duration = duration == 90 ? 1800 : 90;
            durationLabel.text = duration == 90 ? "90 секунд" : "30 минут";
        }

        private void StartCapture()
        {
            if (capture.Running) return;
            if (residentialBenchmark) { PrepareResidentBenchmark(); SetInterior(true); }
            report = new RunReport
            {
                runId = Guid.NewGuid().ToString("N"),
                sourceRevision = revision,
                buildGuid = Application.buildGUID,
                appVersion = Application.version,
                unityVersion = Application.unityVersion,
                android = SystemInfo.operatingSystem,
                device = SystemInfo.deviceModel,
                mode = extended ? "B" : "A",
                startUtc = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture),
                requestedSeconds = duration,
                start = ReadConfiguration(),
                measurementSource = "Unity Update / Time.unscaledDeltaTime; application intervals, not presented frames",
                limitations = "CPU/GPU time, Android PSS, temperatures: N/A in app; collect externally. First partial sample omitted."
            };
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
            if (suite != null) { report.suiteId = suite.sessionId; report.suiteStep = suiteIndex + 1; }
#endif
            nextHud = Time.unscaledTime;
            live.text = "Расширенный наблюдатель";
            live.transform.parent.gameObject.SetActive(extended);
            foreach (Button button in lockedDuringRun) button.interactable = false;
            stopButton.interactable = true;
            exportButton.interactable = false;
            if (residentialBenchmark) ResetLot();
            else marker.localPosition = new Vector3(2.8f, 0.4f, 0);
            SetStatus($"Тест {report.mode}: {duration} секунд. Не сворачивать приложение.");
            capture.Start(duration);
        }

        private void FinishCapture(string reason)
        {
            if (report == null || report.summary != null) return;
            capture.Stop(reason);
            report.result = capture.Result;
            report.endUtc = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture);
            report.end = ReadConfiguration();
            report.summary = capture.Summarize();
            if (residentialBenchmark)
            {
                report.residentDistance = residentDistance;
                report.residentArrivals = residentArrivals;
                EndResidentBenchmark();
                ResetLot();
            }
            live.transform.parent.gameObject.SetActive(false);
            foreach (Button button in lockedDuringRun) button.interactable = true;
            stopButton.interactable = false;
            exportButton.interactable = capture.Count > 0;
            SetStatus($"Тест {report.result}: {report.summary.averageFps:F1} FPS | P99 {report.summary.p99Ms:F1} мс");
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
            FinishAutomationRun();
#endif
        }

        private Configuration ReadConfiguration()
        {
            var rp = GraphicsSettings.currentRenderPipeline as UniversalRenderPipelineAsset;
            return new Configuration
            {
                workload = Workload, geometryTriangles = lotTriangles, materialBatches = lotBatches,
                graphicsApi = SystemInfo.graphicsDeviceType.ToString(),
                gpu = SystemInfo.graphicsDeviceName,
                quality = QualitySettings.names[QualitySettings.GetQualityLevel()],
                renderPipeline = rp == null ? "N/A" : rp.name,
                colorSpace = QualitySettings.activeColorSpace.ToString(),
                width = Screen.width, height = Screen.height,
                targetFps = Application.targetFrameRate,
                vSync = QualitySettings.vSyncCount,
                refreshHz = Screen.currentResolution.refreshRateRatio.value,
                renderScale = rp == null ? -1 : rp.renderScale,
                msaa = rp == null ? -1 : rp.msaaSampleCount,
                hdr = rp != null && rp.supportsHDR,
                mainLightShadows = rp != null && rp.supportsMainLightShadows,
                shadowDistance = rp == null ? -1 : rp.shadowDistance,
                dynamicResolution = Camera.main != null && Camera.main.allowDynamicResolution
            };
        }

        private void RefreshMetadata()
        {
            Configuration c = ReadConfiguration();
            string shortRevision = revision.Length > 8 ? revision.Substring(0, 8) : revision;
            metadata.text = $"EverLife {Application.version} • {(residentialBenchmark ? "Жизнь дома" : "Technical Foundation")} • {shortRevision}\n" +
                            $"{c.graphicsApi} | {c.width}×{c.height} | URP {c.renderScale:F2} | MSAA {c.msaa}× | {c.targetFps} FPS";
        }

        private void Export() => ExportReport();

        private bool ExportReport()
        {
            if (report == null || report.summary == null || capture.Running || capture.Count == 0) return false;
            try
            {
                string dir = Path.Combine(Application.persistentDataPath, "foundation", "reports", report.runId);
                Directory.CreateDirectory(dir);
                string csvPath = Path.Combine(dir, "frames.csv");
                using (var writer = new StreamWriter(csvPath, false, new UTF8Encoding(false)))
                {
                    writer.WriteLine("frame,frame_ms");
                    for (int i = 0; i < capture.Count; i++)
                    {
                        writer.Write(i + 1);
                        writer.Write(',');
                        writer.WriteLine(capture.GetMilliseconds(i).ToString("R", CultureInfo.InvariantCulture));
                    }
                }
                File.WriteAllText(Path.Combine(dir, "report.json"), JsonUtility.ToJson(report, true), new UTF8Encoding(false));
                SetStatus("Отчёт сохранён: " + report.runId);
                Debug.Log("EVERLIFE_REPORT " + dir);
                return true;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
            {
                SetStatus("Ошибка экспорта: " + ex.Message);
                return false;
            }
        }

        private void OnApplicationPause(bool paused)
        {
            BlockGesture();
            if (!paused) return;
            if (capture.Running) FinishCapture("interrupted_background");
#if EVERLIFE_INTERNAL_AUTOMATION && UNITY_ANDROID && !UNITY_EDITOR
            if (suite != null) EndAutomation("interrupted_background");
#endif
            if (residentialBenchmark) SaveLife(false);
            if (dirty) Save();
        }

        private void OnApplicationQuit() { if (residentialBenchmark) SaveLife(false); }

        private void OnDestroy()
        {
            if (touchEnabled) UnityEngine.InputSystem.EnhancedTouch.EnhancedTouchSupport.Disable();
            foreach (Material material in materials) if (material != null) Destroy(material);
            foreach (Mesh mesh in lotMeshes) if (mesh != null) Destroy(mesh);
            if (lotGrain != null) Destroy(lotGrain);
            if (playPalette != null) Destroy(playPalette);
        }
    }
}
