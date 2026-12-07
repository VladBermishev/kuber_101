# Анализ тональности в Minikube

Java 21, Spring Boot MVC, Actuator, Micrometer, Prometheus и Grafana. Словарный классификатор поддерживает короткие фразы на русском и английском. Пример из задания — `GET /api/sentiment?text=hello` возвращает `{"sentiment":"positive"}`. Совпадения считаются по целым словам без учёта регистра. При равном счёте результат `neutral`. Сарказм, отрицание и словоформы требуют более сложной модели. Пустое, отсутствующее значение и текст длиннее 2000 единиц UTF-16 дают HTTP 400.

[Отчёт, 10 страниц](docs/report.pdf) · [Презентация, 13 слайдов](docs/presentation.pdf) · [Зафиксированный вывод проверок](../evidence)

## Локальный запуск без кластера

Для сборки нужны JDK 21, Maven 3.9 и доступ к Maven Central.

```bash
mvn clean verify
java -jar target/sentiment-1.0.jar
# В другом терминале
curl -fsSG localhost:8080/api/sentiment --data-urlencode 'text=Ужасно!'
curl -fsS localhost:8081/actuator/health/readiness
curl -fsS localhost:8081/actuator/prometheus | grep http_server_requests_seconds_count
```

## Стенд из двух узлов

Установите Docker, kubectl, Helm и Minikube. Для Linux x86-64 команды установки Minikube приведены ниже. На каждый узел запрошено 4 vCPU и 8192 МБ памяти. Docker должен иметь достаточно ресурсов для обоих узлов и доступ к реестрам. [Установка для других платформ](https://minikube.sigs.k8s.io/docs/start/)

```bash
curl -fLO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube
minikube version
./scripts/deploy.sh
```

Сценарий использует профиль и контекст `sentiment`, проверяет размер образа в байтах (<150 000 000), загружает его на узлы, включает ingress и metrics-server, устанавливает kube-prometheus-stack и применяет манифесты. Проба готовности исключает запускающиеся реплики из балансировки. Ingress направляет только префикс /api, а LoadBalancer открывает порт 80. Для порта управления выделен отдельный внутренний Service. Версию установленного чарта показывает `helm --kube-context sentiment -n monitoring list`.

## Проверка маршрута и балансировщика

```bash
kubectl --context sentiment -n ingress-nginx port-forward svc/ingress-nginx-controller 8088:80
# В другом терминале
curl -fsS -H 'Host: sentiment.test' 'http://localhost:8088/api/sentiment?text=hello'
minikube -p sentiment tunnel
# Пока tunnel работает, в отдельном терминале
ip=$(kubectl --context sentiment -n sentiment get svc sentiment -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
curl -fsSG "http://$ip/api/sentiment" --data-urlencode 'text=плохо'
kubectl --context sentiment -n sentiment get endpointslices -l kubernetes.io/service-name=sentiment -o wide
```

## Нагрузка и наблюдение

```bash
kubectl --context sentiment -n sentiment top pods
kubectl --context sentiment -n sentiment get hpa -w
# В другом терминале
kubectl --context sentiment -n sentiment create -f scripts/load.yaml
kubectl --context sentiment -n monitoring get pods
kubectl --context sentiment -n monitoring port-forward svc/prometheus-kube-prometheus-prometheus 9090:9090
```

В Prometheus откройте /targets и найдите `serviceMonitor/sentiment/sentiment`. Запрос `up{namespace="sentiment",service="sentiment-metrics"}` должен вернуть по единице для каждой готовой цели. Для Grafana выполните команды ниже и откройте http://localhost:3000/d/sentiment . Логин — admin. Пароль выводится только локально.

```bash
kubectl --context sentiment -n monitoring get secret prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo
kubectl --context sentiment -n monitoring port-forward svc/prometheus-grafana 3000:80
```

Job создаёт до восьми параллельных потоков на три минуты. Сравните доступные реплики, CPU, запросы/с и p95 до нагрузки, во время неё и после завершения. Для rate нужны как минимум две выборки. HPA использует средний CPU относительно запроса 100m на pod. При стабильной нагрузке выше 60% число реплик должно вырасти, после окна стабилизации снизиться до трёх. Если CPU остаётся ниже цели, проверьте реальные запросы и мощность генератора. При `<unknown>` проверьте metrics-server через `kubectl top pods` и события `kubectl describe hpa` в контексте и namespace sentiment. Для остановки стенда с сохранением данных выполните `minikube stop -p sentiment`.

## Результаты стенда

Финальный образ занимает 140 805 705 байт. Три pod прошли проверку готовности. Ingress вернул ожидаемые ответы на английском и русском. Prometheus опрашивал три цели, Grafana отобразила нагрузку, HPA увеличил число реплик с трёх до семи. Оба узла, sentiment и sentiment-m03, находятся в состоянии Ready. [Журнал развёртывания](../evidence/live/deploy-retry-2.log) · [Наблюдения HPA](../evidence/live/hpa.log) · [Состояние узлов](../evidence/second-node.png)

Автономная Git-копия сдачи поставляется файлом `sentiment.bundle`. Для восстановления истории выполните `git clone sentiment.bundle sentiment-project`.
