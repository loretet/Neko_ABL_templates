# Load GPU modules and JSON-Fortran
ml craype-accel-amd-gfx90a rocm/6.3.3 PrgEnv-cray && module use /cfs/klemming/pdc/projects/hpcrd/modules && ml hpcrd json-fortran/8.3.0-cce-18.0.1-bjoug3p

# Export useful env variables
export MPICH_GPU_SUPPORT_ENABLED=1
