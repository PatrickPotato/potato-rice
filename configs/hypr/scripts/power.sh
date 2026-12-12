#!/usr/bin/env bash
#    ___                    
#   / _ \___ _    _____ ____
#  / ___/ _ \ |/|/ / -_) __/
# /_/   \___/__,__/\__/_/   
#                           

terminate_clients() {
  	TIMEOUT=5
	# Get a list of all client PIDs in the current Hyprland session
	client_pids=$(hyprctl clients -j | jq -r '.[] | .pid')

	# Send SIGTERM (kill -15) to each client PID and wait for termination
	for pid in $client_pids; do
		echo ":: Enviando SIGTERM al PID $pid"
		kill -15 $pid
	done

	start_time=$(date +%s)
	for pid in $client_pids; do
		# Wait for the process to terminate
		while kill -0 $pid 2>/dev/null; do
		current_time=$(date +%s)
		elapsed_time=$((current_time - start_time))

		if [ $elapsed_time -ge $TIMEOUT ]; then
			echo ":: Tiempo de espera agotado."
			return 0
		fi

		echo ":: Esperando a que termine el PID $pid..."
		sleep 1
		done

		echo ":: El PID $pid ha terminado."
	done
	bash $HOME/.config/dotfiles/listeners.sh --stopall
}

if [[ "$1" == "exit" ]]; then
	echo ":: Salir"
	terminate_clients
	sleep 0.5
	hyprctl dispatch "hl.dsp.exit()"
	sleep 2
fi

if [[ "$1" == "lock" ]]; then
	echo ":: Bloquear"
	sleep 0.5
	hyprlock
fi

if [[ "$1" == "reboot" ]]; then
	echo ":: Reiniciar"
	terminate_clients
	sleep 0.5
	systemctl reboot
fi

if [[ "$1" == "shutdown" ]]; then
	echo ":: Apagar"
	terminate_clients
	sleep 0.5
	systemctl poweroff
fi

if [[ "$1" == "suspend" ]]; then
	echo ":: Suspender"
	sleep 0.5
	systemctl suspend
fi

if [[ "$1" == "hibernate" ]]; then
	echo ":: Hibernar"
	sleep 1
	systemctl hibernate
fi
