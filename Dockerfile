FROM rocker/r-ver:4.4.3

ENV DEBIAN_FRONTEND=noninteractive

# Install Python 3 (expected to be 3.11.x or similar on this base) and other system dependencies.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    python3-full \
    # System dependencies for R packages
    libpq-dev \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libcairo2-dev \
    libxt-dev \
    libudunits2-dev \
    libgdal-dev \
    libgeos-dev \
    libproj-dev \
    && rm -rf /var/lib/apt/lists/*

# Ensure pip3 is the default pip.
RUN update-alternatives --install /usr/bin/pip pip /usr/bin/pip3 1

# Check R version (should be 4.4.3)
RUN R -e "print(R.version.string)"
# Check Python version
RUN python3 --version
RUN pip --version

# Install renv R package
RUN R -e "install.packages('renv', repos = 'https://cloud.r-project.org')"

# Define R project root and library path
ENV R_PROJECT_ROOT=/app/R
ENV RENV_PATHS_LIBRARY=${R_PROJECT_ROOT}/renv/library

# Create the R project and library directories
RUN mkdir -p ${RENV_PATHS_LIBRARY}

# Set working directory for R related operations
WORKDIR ${R_PROJECT_ROOT}

# Copy R specific files
COPY ./R/renv.lock renv.lock
COPY ./R/.Rprofile .Rprofile
COPY ./R/renv/activate.R renv/activate.R
COPY ./R/renv/settings.json renv/settings.json
COPY ./R/src ./src
COPY ./R/cache ./cache
COPY ./R/sessions/analysis.RData ./sessions/analysis.RData

RUN R -e "renv::restore()"

# Ensure the R package ranger is installed
RUN R -e "if (!requireNamespace('ranger', quietly = TRUE)) { install.packages('ranger', repos = 'https://cloud.r-project.org') }"

# Attempt to restore renv environment
RUN echo "Current R project directory:" && pwd && \
    echo "Files in R project directory:" && ls -lah && \
    R -e " \
        if (!file.exists('renv.lock')) { \
            stop('renv.lock not found in R project directory!'); \
        }; \
        print(paste('Using RENV_PATHS_LIBRARY:', Sys.getenv('RENV_PATHS_LIBRARY'))); \
        library(renv); \
        print(sessionInfo()); \
        print('Attempting renv::restore()...'); \
        tryCatch({ \
            renv::restore(prompt = FALSE); \
            print('renv::restore() completed successfully.'); \
        }, error = function(e) { \
            print('RENV RESTORE FAILED:'); \
            print(conditionMessage(e)); \
            print('----------- FULL ERROR OBJECT -----------'); \
            print(e); \
            print('----------- TRACEBACK -----------'); \
            traceback(); \
            quit(status = 1, save = 'no'); \
        })"

# --- Python Application Setup ---
WORKDIR /app/python_app

# Create a virtual environment & activate it for subsequent RUN commands
# python3-full is often needed for all venv features
RUN python3 -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Assuming requirements.txt is at ./Python/requirements.txt in your build context
COPY ./Python/requirements.txt ./requirements.txt
# Install packages into the virtual environment using the venv's pip
RUN pip install --no-cache-dir -r requirements.txt

# Copies the entire ./Python directory (from your build context)
# into /app/python_app in the image.
COPY ./Python /app/python_app

EXPOSE 8080

# ENTRYPOINT uses python/uvicorn from the virtual environment due to PATH modification
ENTRYPOINT ["uvicorn", "src.api:app", "--host", "0.0.0.0", "--port", "8080"]
