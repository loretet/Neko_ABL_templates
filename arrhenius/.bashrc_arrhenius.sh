# .bashrc

# Source global definitions
if [ -f /etc/bashrc ]; then
	. /etc/bashrc
fi

# User specific environment
if ! [[ "$PATH" =~ "$HOME/.local/bin:$HOME/bin:" ]]
then
    PATH="$HOME/.local/bin:$HOME/bin:$PATH"
fi
export PATH

# Uncomment the following line if you don't like systemctl's auto-paging feature:
# export SYSTEMD_PAGER=

# User specific aliases and functions
if [ -d ~/.bashrc.d ]; then
	for rc in ~/.bashrc.d/*; do
		if [ -f "$rc" ]; then
			. "$rc"
		fi
	done
fi

unset rc


# Sample .bashrc for SuSE Linux
# Copyright (c) SuSE GmbH Nuernberg

# There are 3 different types of shells in bash: the login shell, normal shell
# and interactive shell. Login shells read ~/.profile and interactive shells
# read ~/.bashrc; in our setup, /etc/profile sources ~/.bashrc - thus all
# settings made here will also take effect in a login shell.
#
# NOTE: It is recommended to make language settings in ~/.profile rather than
# here, since multilingual X sessions would not work properly if LANG is over-
# ridden in every subshell.

# Some applications read the EDITOR variable to determine your favourite text
# editor. So uncomment the line below and enter the editor of your choice :-)
#export EDITOR=/usr/bin/vim
#export EDITOR=/usr/bin/mcedit

# For some news readers it makes sense to specify the NEWSSERVER variable here
#export NEWSSERVER=your.news.server

# If you want to use a Palm device with Linux, uncomment the two lines below.
# For some (older) Palm Pilots, you might need to set a lower baud rate
# e.g. 57600 or 38400; lowest is 9600 (very slow!)
#
#export PILOTPORT=/dev/pilot
#export PILOTRATE=115200

test -s ~/.alias && . ~/.alias || true


# Better color scheme
case "$TERM" in
    xterm-color|*-256color) color_prompt=yes;;
esac

if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
    # We have color support; assume it's compliant with Ecma-48
    # (ISO/IEC-6429). (Lack of such support is extremely rare, and such
    # a case would tend to support setf rather than setaf.)
    color_prompt=yes
    else
    color_prompt=
     fi
fi

if [ "$color_prompt" = yes ]; then
    PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\] '  # username@hostname in bold green
    PS1+='\[\033[01;34m\]\w\[\033[00m\] '  # current directory in bold blue
    PS1+='>> '  # end prompt with ">>"
else
    PS1='${debian_chroot:+($debian_chroot)}\u@\h \w >> '  # Non-colored fallback
fi


unset color_prompt force_color_prompt

case "$TERM" in
xterm*|rxvt*)
    PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
    ;;
*)
    ;;
esac

if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    alias ll='ls -lhr --color=auto'
    alias dir='dir --color=auto'
    alias vdir='vdir --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

alias ..="cd .."
alias bashrc="vi ~/.bashrc"
alias ll='ls -lh'
alias ld='du -bsh *'
alias mq="squeue --me --format='%.18i %.11j  %.15a %.9M %.6D %16S   %Z' | column -t"
alias tailb='tail -9 ~/.bashrc'
alias touchx='install -m 764 /dev/null' # makes file executable by user by default
alias vi="vim" # default to vim instead of vi
alias sourcebash="source ~/.bashrc"
export KTH_PROJ_GPU="naiss2025-3-39-gpu"
export KTH_PROJ_CPU="naiss2025-3-39-cpu"
export BOLIN_PROJ_GPU="naiss2026-1-3-gpu"
export BOLIN_PROJ_CPU="naiss2026-1-3-cpu"
export ABL_PROJ_GPU="naiss2026-3-667-gpu"
export ABL_PROJ_CPU="naiss2026-3-667-cpu"
alias cdabl="cd /nobackup/proj/disk/abl-simulations/personal/ldl"
alias cdkth="cd /nobackup/proj/disk/kthmech/personal/ldl"
alias cdbolin="cd /nobackup/proj/disk/bolinc/personal/ldl"

# To compile for GPU on ARRHENIUS, you have to get an interactive node and load the GPU build module: 
alias get_gpu_node="interactive -A $KTH_PROJ_GPU -p gpu --gpus 1 -t 00:15:00"

# Then load the modules and variables/software:
alias mlneko_gpu="source ~/gpu_env.sh"
alias mlneko_cpu="source ~/cpu_env.sh"

# And finally make clean, ./regen.sh and configure:
# CPU:
config_cpu() {
    ./configure --prefix=$PWD FC=mpifort CC=mpicc CFLAGS="-O3" FCFLAGS="-O3" --enable-openmp
}
# GPU:
config_gpu() {
	./configure --prefix=$PWD  CC=gcc FC=gfortran MPICC=mpicc MPIFC=mpif90 CFLAGS="-O3" FCFLAGS="-O3 -I/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0/include" --with-cuda=${CUDA_HOME} NVCC=nvcc CUDA_ARCH="-arch=sm_90" CUDA_CFLAGS="-O2 -DHAVE_DEVICE_MPI=1" --enable-device-mpi --enable-openmp --with-hdf5=/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0 LDFLAGS="-L/usr/lib64 -lstdc++"
}

# To switch between CPU and GPU versions of Neko (if present):
clean_neko_path() {
    PATH=$(
        printf "%s" "$PATH" \
        | tr ':' '\n' \
        | grep -v '^/home/ldl/neko_cpu/bin$' \
        | grep -v '^/home/ldl/neko_gpu/bin$' \
        | paste -sd ':' -
    )
}
neko_cpu() {
    clean_neko_path
    export NEKO_PATH="/home/ldl/neko_cpu/"
    export PATH="$PATH:$NEKO_PATH/bin"
}
neko_gpu() {
    clean_neko_path
    export NEKO_PATH="/home/ldl/neko_gpu/"
    export PATH="$PATH:$NEKO_PATH/bin"
}

# Make neko using the optimised preconditioner and direct linear solver (for boxes) made by Tim:
make_neko() {
	local user_file="$1"
	cp ~/neko_extra_nla/fdm/box_fdm.F90 ~/neko_extra_nla/fdm/fdm_dev.hip .
	cp fdm_dev.hip fdm_dev.cu 
	makeneko box_fdm.F90 fdm_dev.cu "$user_file"
}

# Use makedepf90 to compile Neko with dependencies after adding new files:
export PATH=$PATH:/home/ldl/makedepf90/bin/
alias makedepf90="/home/ldl/makedepf90/bin/makedepf90"
# NOTE:
# makedepf90 has to be downloaded from here: 
#    https://salsa.debian.org/science-team/makedepf90
# after downloading it, run:
#    ./configure --prefix=$PWD && make && make install
# Then, test if it works by going to neko/src and running make depend
# If it doesn't work (likely), open Makefile and:
#    - search for "MAKEDEPF90" and set it to MAKEDEPF90 = makedepf90 (alias above)
#    - search for "depend:" and uncomment that line and the one below
# Now it should work. Run make clean  and  make depend to test

# make every file accessible by LES ABL group:
umask 002

# Linux important command lines:
# search for a file:   find /path -type f -name filename
# look for a command in your history:  history | grep command   ("|" is the "piping" symbol))
# delete every line from a file starting from line X:   sed -i 'X,$d' n_20.his
# visualise a specific line from file:   head -n X file_name | tail -1
# show size of a directory:   du -sh /directory/path/
# substitute patterns in a file:   sed -i "s/pattern_old/pattern_new/g" file
# run job after another:    sbatch --dependency=afterany:10237724 c_python_run.sh
