export HOME=/root

set -x
set -e


# Captured using pip3 freeze on image after packages installed with no versions
cd /root

export PYNQ_VENV=/usr/local/share/pynq-venv

python3 -m venv --system-site-packages $PYNQ_VENV
echo "source $PYNQ_VENV/bin/activate" > /etc/profile.d/pynq_venv.sh
source /etc/profile.d/pynq_venv.sh

python3 -m pip install pip==22.0.2

# requirements.txt pins 123 runtime packages but no BUILD dependencies, so any
# sdist resolves them to whatever PyPI serves today. argon2-cffi-bindings==21.2.0
# has no armhf wheel and must build from source, which pulls setuptools-scm 10.x
# -> vcs-versioning>=2 -> packaging>=26.2, while jammy ships packaging 21.3:
#   pkg_resources.ContextualVersionConflict: (packaging 21.3,
#     Requirement.parse('packaging>=26.2'), {'vcs-versioning'})
# setuptools-scm <8 is period-appropriate, needs only packaging>=20, and has no
# vcs-versioning dependency. PIP_CONSTRAINT is inherited by the nested pip that
# populates each build-isolation environment, so this covers every sdist here.
cat > /root/build-constraints.txt <<'EOC'
setuptools-scm<8
EOC
export PIP_CONSTRAINT=/root/build-constraints.txt

python3 -m pip install -r requirements.txt
rm requirements.txt /root/build-constraints.txt
