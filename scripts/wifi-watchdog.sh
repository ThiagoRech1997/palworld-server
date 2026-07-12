#!/usr/bin/env bash
# Watchdog para o Wi-Fi RTL8821CE (rtw88_8821ce), cujo firmware trava
# esporadicamente ("failed to send h2c command"). Quando o gateway fica
# inalcançável, recarrega o driver e reativa a conexão — recuperação em
# ~15s sem reiniciar a máquina. Pensado para rodar via systemd (root).

set -u

IFACE="${IFACE:-wlp2s0}"
CONNECTION="${CONNECTION:-Star_Gate}"
INTERVAL="${INTERVAL:-30}"
FAILURES_BEFORE_RESET=3

fails=0
while true; do
    gw=$(ip route show default dev "$IFACE" 2>/dev/null | awk '{print $3; exit}')
    if [ -n "${gw:-}" ] && ping -c 1 -W 3 -I "$IFACE" "$gw" >/dev/null 2>&1; then
        fails=0
    else
        fails=$((fails + 1))
        echo "sem resposta do gateway (${fails}/${FAILURES_BEFORE_RESET})"
        if [ "$fails" -ge "$FAILURES_BEFORE_RESET" ]; then
            echo "rede morta; recarregando driver rtw88_8821ce"
            nmcli device disconnect "$IFACE" >/dev/null 2>&1
            modprobe -r rtw88_8821ce && sleep 2 && modprobe rtw88_8821ce
            sleep 5
            nmcli connection up "$CONNECTION" >/dev/null 2>&1 \
                && echo "conexao reativada" \
                || echo "falha ao reativar conexao; nova tentativa no proximo ciclo"
            fails=0
        fi
    fi
    sleep "$INTERVAL"
done
