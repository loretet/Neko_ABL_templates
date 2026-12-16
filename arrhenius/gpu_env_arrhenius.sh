# Load GPU modules
module purge
ml GPU/buildenv-gcccuda/2026.03-cu13.0
# ml GPU/Python/3.13.5-bare-gcc-2025b-eb # potentially load Python module: currently using the home/ env 

# Export useful env variables
export OMP_PLACES=cores
export OMP_PROC_BIND=close                      # only useful if using OpenMP

#Export variables to improve scaling on GH-200
export CUDA_VISIBLE_DEVICES=$SLURM_LOCALID
export NEKO_THP_DISABLE=1                         # huge pages off
exec numactl --membind="$SLURM_LOCALID" "$@"      # memory binding

# Load pySEMTools (to adapt from Adalberto)
#source /nobackup/proj/disk/kthmech/personal/adperez/gpu_software/python_3.13.5_gpu/bin/activate # Activate python enviroment
#source /nobackup/proj/disk/kthmech/personal/adperez/gpu_software/pySEMTools/3rd_party/install/env.sh # Activate pysemtools 3rd party

# Load JSON-Fortran and HDF5
source /nobackup/proj/disk/kthmech/shared/software/json-fortran/install/GPU_buildenv-gcccuda_2026.03-cu13.0/env.sh
#source /nobackup/proj/disk/kthmech/shared/software/json-fortran/install/buildenv-gcc_2026.03-mpich/env.sh
export PATH=/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0/bin:$PATH
export LIBRARY_PATH=/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0/lib:$LIBRARY_PATH
export CPATH=/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0/include:$CPATH
export PKG_CONFIG_PATH=/software/sse2/el9_gh200/easybuild/prefix/software/HDF5/1.14.6-gmpichcnvpl-14.3.0/lib/pkgconfig:$PKG_CONFIG_PATH

# Log the modules loaded
ml list
