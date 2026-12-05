# Star Burger

Сайт доставки еды «Star Burger». Сеть ресторанов с единым меню: пользователь выбирает блюда, оформляет заказ, а система автоматически подсказывает ближайшие рестораны для его приготовления.

[Рабочий сайт](https://tstdplmnt.site/)

## Технологический стек

- **Бэкенд:** Python 3.13, Django 6.1, Django REST Framework
- **БД:** PostgreSQL 19 (Docker), SQLite (fallback без `DATABASE_URL`)
- **Фронтенд:** JavaScript, React 17, Parcel 2 (Node.js 16.16)
- **Запуск:** Docker, Docker Compose, Gunicorn
- **Прод-прокси:** Nginx на хосте (reverse-proxy, статика и медиа)
- **Мониторинг ошибок:** Rollbar
- **Геокодинг:** Yandex Geocoder API (расчёт расстояний от ресторана до клиента)
- **Хранение сессий:** Django sessions в БД

## Интерфейсы сайта

- **Публичная часть (`/`)** — выбор блюд из меню и оформление заказа без регистрации.
- **Кабинет менеджера (`/manager/`)** — обработка заказов: подтверждение, выбор ресторана-исполнителя, просмотр доступных ресторанов и расстояния до них.
- **Админка (`/admin/`)** — управление товарами, ресторанами, заказами и остальным контентом.

## Переменные окружения

Создай файл `.env` в корне проекта на основе `.env.example`:

```bash
cp .env.example .env
```

### Обязательные переменные

| Переменная | Описание |
|------------|----------|
| `SECRET_KEY` | Секретный ключ Django. Сгенерировать: `python -c "import secrets; print(secrets.token_urlsafe(50))"` |
| `DATABASE_URL` | URL подключения к БД. В Docker Compose хост БД — `db`: `postgres://user:password@db:5432/star_burger` |
| `POSTGRES_DB` | Имя базы, которую создаёт контейнер PostgreSQL. Должно совпадать с `DATABASE_URL`. |
| `POSTGRES_USER` | Пользователь PostgreSQL. Должен совпадать с `DATABASE_URL`. |
| `POSTGRES_PASSWORD` | Пароль PostgreSQL. Должен совпадать с `DATABASE_URL`. |

### Необязательные переменные

| Переменная | По умолчанию | Описание |
|------------|--------------|----------|
| `DEBUG` | `False` | Режим отладки. **Никогда не включай в проде**. |
| `ALLOWED_HOSTS` | `127.0.0.1,localhost` | Список доменов/IP, с которых разрешён доступ к сайту. |
| `CSRF_TRUSTED_ORIGINS` | пусто | Полные origin для HTTPS, например `https://your-domain.example`. |
| `YANDEX_GEOCODER_API_KEY` | `None` | Ключ [Яндекс.Геокодера](https://yandex.ru/dev/geocode/). Нужен для расчёта расстояний на странице менеджера. Без ключа заказы отображаются, но рестораны с расстояниями не будут предложены. |
| `GEOCODER_PLACE_TTL` | `86400` | Время кэширования координат в БД (секунды). |
| `ROLLBAR_ACCESS_TOKEN` | `None` | Токен для [Rollbar](https://rollbar.com/). |
| `ROLLBAR_ENVIRONMENT` | `production` в проде | Окружение для логов в Rollbar (`production`, `staging` и др.) |

`.env` находится в `.gitignore` и не должен попадать в репозиторий.

## Локальный запуск через Docker Compose

Установи [Docker](https://docs.docker.com/get-docker/) и Docker Compose.

```bash
git clone https://github.com/0rcb0n3-lab/star-burger.git
cd star-burger
cp .env.example .env
```

Заполни в `.env` как минимум `SECRET_KEY` и пароль БД (`POSTGRES_PASSWORD`
и такой же пароль внутри `DATABASE_URL`). Для локальной разработки оставь
`DEBUG=True` и `ALLOWED_HOSTS=127.0.0.1,localhost`.

Запусти стек:

```bash
docker compose up
```

Поднимутся три контейнера:

| Сервис | Что делает |
|--------|------------|
| `db` | PostgreSQL 19, данные в volume `postgres_data` |
| `web` | Django `runserver` на `0.0.0.0:8000` |
| `frontend` | Parcel в watch-режиме, собирает бандлы в volume `bundles_data` |

В другом терминале примени миграции и создай суперпользователя:

```bash
docker compose exec web python manage.py migrate
docker compose exec web python manage.py createsuperuser
```

Сайт: [http://localhost:8000](http://localhost:8000),
админка: [http://localhost:8000/admin/](http://localhost:8000/admin/),
кабинет менеджера: [http://localhost:8000/manager/](http://localhost:8000/manager/).

Первая сборка фронтенда занимает время — дождись, пока в логах `frontend`
появится сообщение о сборке:

```bash
docker compose logs -f frontend
```

Остановить стек:

```bash
docker compose down
```

Данные БД лежат в volume `postgres_data`, загруженные файлы — в `./media`
на хосте (bind mount). И то, и другое переживает остановку и пересоздание
контейнеров. **Не запускай `docker compose down -v`** — флаг `-v` удалит
volume с базой данных.

Полезные команды:

```bash
docker compose up -d                 # запуск в фоне
docker compose logs -f web           # логи Django
docker compose logs -f frontend      # логи сборки фронтенда
docker compose exec web python manage.py shell
docker compose build                 # пересобрать образы
docker compose down                  # остановить без удаления данных
```

## Запуск без Docker

Если Docker недоступен, стек можно запустить вручную. Понадобятся два
терминала и PostgreSQL.

### Бэкенд

```bash
python -m venv venv
source venv/bin/activate  # Linux/macOS
pip install -r requirements.txt
cp .env.example .env
```

Для SQLite не указывай `DATABASE_URL`. Для PostgreSQL укажи локальный URL,
например `postgres://user:password@127.0.0.1:5432/star_burger`, и примени
миграции:

```bash
python manage.py migrate
python manage.py runserver
```

### Фронтенд

```bash
npm ci
./node_modules/.bin/parcel watch bundles-src/index.js --dist-dir bundles --public-url="./"
```

## Продакшн-деплой на сервер

### Требования к серверу

- Ubuntu 22.04+
- Docker и Docker Compose v2
- Git
- Nginx на хосте (для HTTPS и раздачи статики/медиа)
- Certbot для сертификата Let's Encrypt

Nginx и Certbot намеренно не докеризированы: они общие для всех сайтов на
сервере и проще в обслуживании. Приложение полностью работает в контейнерах.

### Первичная настройка

1. Установи Docker:

```bash
apt update
apt install -y docker.io docker-compose-v2
systemctl enable --now docker
usermod -aG docker $USER
```

В репозитории Ubuntu пакет Compose v2 называется `docker-compose-v2`; при
установке Docker CE из официального репозитория — `docker-compose-plugin`.
Перелогинься и проверь `docker compose version`.

2. Установи Nginx:

```bash
apt install -y nginx
systemctl enable nginx
```

3. Клонируй проект:

```bash
mkdir -p /opt
git clone https://github.com/0rcb0n3-lab/star-burger.git /opt/star-burger
cd /opt/star-burger
```

4. Создай `.env` и заполни продакшн-значения:

```bash
cp .env.example .env
```

```env
SECRET_KEY=сгенерированный_ключ
YANDEX_GEOCODER_API_KEY=ключ_геокодера
DATABASE_URL=postgres://star_burger_user:пароль@db:5432/star_burger
POSTGRES_DB=star_burger
POSTGRES_USER=star_burger_user
POSTGRES_PASSWORD=пароль
DEBUG=False
ALLOWED_HOSTS=ip_или_домен_сервера
CSRF_TRUSTED_ORIGINS=https://ваш_домен
ROLLBAR_ACCESS_TOKEN=токен_rollbar
ROLLBAR_ENVIRONMENT=production
```

5. Настрой хостовый Nginx. Возьми HTTP-шаблон `deploy/nginx-star-burger.conf`,
   замени `server_name` и при необходимости путь `/opt/star-burger`:

```bash
cp deploy/nginx-star-burger.conf /etc/nginx/sites-available/star-burger
ln -sfn /etc/nginx/sites-available/star-burger /etc/nginx/sites-enabled/star-burger
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable --now nginx
```

Nginx отдаёт `/static/` из `/opt/star-burger/static/`, `/media/` из
`/opt/star-burger/media/` и проксирует остальное на `127.0.0.1:8000`.

6. Получи HTTPS-сертификат:

```bash
apt install -y certbot python3-certbot-nginx
certbot --nginx -d ваш_домен
```

Certbot добавит в конфиг `listen 443 ssl`, пути к сертификату и редирект с
HTTP на HTTPS. Готовый пример итогового конфига —
`deploy/nginx-star-burger-ssl.conf`; используй его, если сертификат уже
выпущен.

Включи таймер автопродления и проверь его:

```bash
systemctl enable --now certbot.timer
certbot renew --dry-run
```

Убедись, что домен в `CSRF_TRUSTED_ORIGINS` совпадает с доменом сертификата,
иначе POST-запросы (оформление заказа, вход в админку) будут падать с CSRF 403.

7. Первый деплой:

```bash
./deploy.sh
docker compose -f docker-compose.prod.yml exec web python manage.py createsuperuser
```

Открой сайт по домену.

### Что делает `deploy.sh`

1. Обновляет код: `git fetch --all --prune && git reset --hard origin/main`.
2. Собирает образы `star-burger-web` и `star-burger-frontend`.
3. Копирует собранные бандлы и Django-статику в `/opt/star-burger/static/`.
4. Применяет миграции.
5. Поднимает контейнеры (`docker compose -f docker-compose.prod.yml up -d`).
6. Отправляет уведомление о деплое в Rollbar, если задан токен.

Скрипт защищён от параллельных запусков через `flock` и падает при любой
ошибке благодаря `set -euo pipefail`.

Обновление сайта после изменений в репозитории:

```bash
cd /opt/star-burger
./deploy.sh
```

### Сохранность данных

| Что | Где | Переживает `down` и пересоздание? |
|-----|-----|-----------------------------------|
| База данных | Docker volume `postgres_data` | да |
| Загруженные файлы (`media/`) | bind mount `./media` | да |
| Статика и бандлы | хостовая папка `./static` | да |

`restart: unless-stopped` поднимает контейнеры после перезагрузки сервера
(при включённой службе Docker). Не используй `docker compose down -v` —
это удалит базу данных.

### Nginx и Certbot на хосте

- **Nginx** раздаёт `/static/` и `/media/`, проксирует запросы на Gunicorn.
- **Certbot** продлевает сертификат через свой systemd-таймер и перезагружает
  Nginx.
- Контейнеры не публикуют порты наружу: `web` слушает только
  `127.0.0.1:8000`.

Проверка:

```bash
systemctl list-timers | grep certbot
certbot renew --dry-run
nginx -t
```

## Полезные команды

```bash
# Статус контейнеров
docker compose -f docker-compose.prod.yml ps

# Логи приложения
docker compose -f docker-compose.prod.yml logs -f web

# Консоль Django
docker compose -f docker-compose.prod.yml exec web python manage.py shell

# Миграции
docker compose -f docker-compose.prod.yml run --rm web python manage.py migrate

# Пересобрать образы
docker compose -f docker-compose.prod.yml --profile build build

# Дамп и восстановление БД
docker compose -f docker-compose.prod.yml exec db pg_dump star_burger -U star_burger_user > /tmp/dump.sql
docker compose -f docker-compose.prod.yml exec -T db psql star_burger -U star_burger_user < /tmp/dump.sql

# Проверка конфига nginx
nginx -t
```

## Примечания

- Фронтенд собирается на Node.js 16.16 — эта версия зафиксирована для
  совместимости с Parcel 2.4. Node 16 снят с поддержки, поэтому в будущем
  стоит обновить зависимости и перейти на актуальный LTS.
- Бэкенд и фронтенд собираются в разные образы и запускаются в разных
  контейнерах. В проде контейнер фронтенда используется как сборщик, а
  готовые бандлы раздаёт хостовый Nginx вместе со статикой Django.

## Цель проекта

Код написан в учебных целях на курсе [dvmn.org](https://dvmn.org/).
