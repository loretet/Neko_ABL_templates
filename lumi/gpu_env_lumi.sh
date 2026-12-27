# Load GPU modules
ml CrayEnv cce/19.0.0 craype-accel-amd-gfx90a rocm/6.3.4 cray-python

# Load modules for the GNU CPU environment
# # OPENMP BUG FIX! # #
ml PrgEnv-gnu cray-mpich/9.0.1
ml craype-accel-amd-gfx90a rocm/6.3.4

# Export useful env variables
export MPICH_GPU_SUPPORT_ENABLED=1
export NEKO_GS_STRTGY=3

# Load JSON-Fortran
export JSON_INSTALL=/users/lorenzol/json-fortran/b
export LD_LIBRARY_PATH=${LD_LIBRARY_PATH}:${JSON_INSTALL}/lib64/
export PKG_CONFIG_PATH=${PKG_CONFIG_PATH}:${JSON_INSTALL}/lib64/pkgconfig
export LD_LIBRARY_PATH=$CRAY_LD_LIBRARY_PATH:$LD_LIBRARY_PATH
