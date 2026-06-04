#!/bin/bash


if [ "$EUID" -ne 0 ]; then
  echo "Помилка: Будь ласка, запускайте скрипт з правами sudo."
  exit 1
fi

ENV_FILE="/opt/nginx-multi/.env"
TEMPLATE_DIR="/opt/nginx-multi/templates"

if [ ! -f "$ENV_FILE" ]; then
  echo "Помилка: Файл параметрів $ENV_FILE не знайдено!"
  exit 1
fi

echo "=== Старт автоматичного деплою Nginx інстансів ==="


while IFS='|' read -r INSTANCE_NAME PORT CONF_DIR LOG_DIR WEB_ROOT || [ -n "$INSTANCE_NAME" ]; do
    
    [[ "$INSTANCE_NAME" =~ ^#.*$ ]] && continue
    [[ -z "$INSTANCE_NAME" ]] && continue

    echo "--------------------------------------------------"
    echo "Обробиться інстанс: $INSTANCE_NAME (Порт: $PORT)"

    
    echo "Creating directories..."
    mkdir -p "$CONF_DIR"
    mkdir -p "$LOG_DIR"
    mkdir -p "$WEB_ROOT"

    
    echo "Generating index.html..."
    echo "<h1>Welcome to instance: $INSTANCE_NAME on port $PORT</h1>" > "$WEB_ROOT/index.html"

    
    chown -R root:www-data "$LOG_DIR"
    chmod 750 "$LOG_DIR"

    
    export INSTANCE_NAME PORT CONF_DIR LOG_DIR WEB_ROOT

    
    echo "Substituting variables into Nginx config..."
    envsubst '$INSTANCE_NAME $PORT $CONF_DIR $LOG_DIR $WEB_ROOT' < "$TEMPLATE_DIR/nginx.conf.template" > "$CONF_DIR/nginx.conf"

    
    echo "Substituting variables into systemd unit..."
    envsubst '$INSTANCE_NAME $PORT $CONF_DIR $LOG_DIR $WEB_ROOT' < "$TEMPLATE_DIR/nginx.service.template" > "/etc/systemd/system/$INSTANCE_NAME.service"

done < "$ENV_FILE"


echo "--------------------------------------------------"
echo "Reloading systemd daemon..."
systemctl daemon-reload


while IFS='|' read -r INSTANCE_NAME PORT CONF_DIR LOG_DIR WEB_ROOT || [ -n "$INSTANCE_NAME" ]; do
    [[ "$INSTANCE_NAME" =~ ^#.*$ ]] && continue
    [[ -z "$INSTANCE_NAME" ]] && continue

    echo "Запуск сервісу $INSTANCE_NAME..."
    systemctl restart "$INSTANCE_NAME"
    systemctl enable "$INSTANCE_NAME"
done < "$ENV_FILE"

echo "--------------------------------------------------"
echo "=== Деплой успішно виконано! ==="
