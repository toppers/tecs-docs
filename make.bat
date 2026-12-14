@ECHO OFF
setlocal EnableExtensions

REM Sphinx documentation build script for Command Prompt (mirrors make.ps1)
pushd "%~dp0"

REM Add Strawberry Perl / Git Perl to PATH if available (for LaTeX/PDF build)
call :add_path "C:\Strawberry\perl\bin"
call :add_path "C:\Users\ykomi\AppData\Local\Programs\StrawberryPerl\perl\bin"
call :add_path "C:\Program Files\Git\usr\bin"

REM Determine SPHINXBUILD
if not defined SPHINXBUILD goto detect_sphinxbuild
if /I "%SPHINXBUILD%" == "sphinx-build" (
	where sphinx-build >NUL 2>NUL
	if errorlevel 1 (
		where uv >NUL 2>NUL
		if not errorlevel 1 set "SPHINXBUILD=uv run sphinx-build"
	)
)
goto sphinxbuild_ready

:detect_sphinxbuild
where uv >NUL 2>NUL
if not errorlevel 1 (
	set "SPHINXBUILD=uv run sphinx-build"
) else (
	set "SPHINXBUILD=sphinx-build"
)

:sphinxbuild_ready
set "SOURCEDIR=docs"
set "BUILDDIR=docs/_build"

REM Extract the first token of SPHINXBUILD to verify command availability
for /f "tokens=1" %%c in ("%SPHINXBUILD%") do set "SPHINX_CMD=%%c"
where %SPHINX_CMD% >NUL 2>NUL
if errorlevel 1 (
	echo.
	echo.The '%SPHINX_CMD%' command was not found. Make sure you have Sphinx or uv
	echo.installed, then set the SPHINXBUILD environment variable to point
	echo.to the full path of the executable. Alternatively you
	echo.may add the directory to PATH.
	echo.
	echo.If you don't have Sphinx installed, grab it from
	echo.http://sphinx-doc.org/
	set "EXITCODE=1"
	goto end
)

if "%~1" == "" goto help

set "TARGET=%~1"
set "EXITCODE=0"

REM Special handling for md (Markdown conversion via rst2md.py)
if /I "%TARGET%" == "md" goto build_md

REM Special handling for md_html (HTML build from docs/_md Markdown)
if /I "%TARGET%" == "md_html" goto build_md_html

REM Special handling for pdf / latexpdfja / latexpdf / md_pdf
if /I "%TARGET%" == "pdf" goto build_pdf
if /I "%TARGET%" == "latexpdfja" goto build_pdf
if /I "%TARGET%" == "latexpdf" goto build_pdf
if /I "%TARGET%" == "md_pdf" goto build_md_pdf

%SPHINXBUILD% -M %TARGET% %SOURCEDIR% %BUILDDIR% %SPHINXOPTS%
set "EXITCODE=%ERRORLEVEL%"
goto end

:help
%SPHINXBUILD% -M help %SOURCEDIR% %BUILDDIR% %SPHINXOPTS%
set "EXITCODE=%ERRORLEVEL%"
goto end

:build_md
shift
set "MD_ARGS="
:collect_md_args
if "%~1" == "" goto run_md
set "MD_ARGS=%MD_ARGS% %1"
shift
goto collect_md_args
:run_md
python "docs\rst2md.py"%MD_ARGS%
set "EXITCODE=%ERRORLEVEL%"
goto end

:build_md_html
%SPHINXBUILD% -b html -c docs docs/_md docs/_md/_build/html %SPHINXOPTS%
set "EXITCODE=%ERRORLEVEL%"
goto end

:build_md_pdf
set "LATEXDIR=docs\_md\_build\latex"
%SPHINXBUILD% -b latex -c docs docs/_md docs/_md/_build/latex %SPHINXOPTS%
set "EXITCODE=%ERRORLEVEL%"
if not "%EXITCODE%" == "0" goto end
goto compile_pdf

:build_pdf
set "LATEXDIR=%BUILDDIR:/=\%\latex"
%SPHINXBUILD% -M latex %SOURCEDIR% %BUILDDIR% %SPHINXOPTS%
set "EXITCODE=%ERRORLEVEL%"
if not "%EXITCODE%" == "0" goto end

:compile_pdf
if not exist "%LATEXDIR%" (
	echo.Error: '%LATEXDIR%' not found. LaTeX sources were not generated. 1>&2
	set "EXITCODE=1"
	goto end
)

pushd "%LATEXDIR%"

set "LATEXMK_PL="
if exist "C:\Users\ykomi\AppData\Local\Programs\MiKTeX\scripts\latexmk\latexmk.pl" (
	set "LATEXMK_PL=C:\Users\ykomi\AppData\Local\Programs\MiKTeX\scripts\latexmk\latexmk.pl"
) else if exist "C:\Program Files\MiKTeX\scripts\latexmk\latexmk.pl" (
	set "LATEXMK_PL=C:\Program Files\MiKTeX\scripts\latexmk\latexmk.pl"
)

set "PERL_EXE="
for /f "delims=" %%p in ('where perl 2^>NUL') do (
	if not defined PERL_EXE set "PERL_EXE=%%p"
)
if not defined PERL_EXE (
	if exist "C:\Strawberry\perl\bin\perl.exe" set "PERL_EXE=C:\Strawberry\perl\bin\perl.exe"
)

set "HAS_NATIVE_UPLATEX=0"
where uplatex >NUL 2>NUL && set "HAS_NATIVE_UPLATEX=1"

set "HAS_NATIVE_DVIPDFMX=0"
where dvipdfmx >NUL 2>NUL && set "HAS_NATIVE_DVIPDFMX=1"

set "HAS_NATIVE_LATEXMK=0"
where latexmk >NUL 2>NUL && set "HAS_NATIVE_LATEXMK=1"

if "%HAS_NATIVE_UPLATEX%" == "1" if defined PERL_EXE if defined LATEXMK_PL goto run_latexmk_pl
if "%HAS_NATIVE_LATEXMK%" == "1" if "%HAS_NATIVE_UPLATEX%" == "1" goto run_latexmk
if "%HAS_NATIVE_UPLATEX%" == "1" if "%HAS_NATIVE_DVIPDFMX%" == "1" goto run_uplatex

where wsl >NUL 2>NUL
if errorlevel 1 (
	echo.Error: uplatex/dvipdfmx were not found. Please install TeX Live or MiKTeX and add it to PATH. 1>&2
	set "EXITCODE=1"
	goto pdf_done
)

set "HAS_WSL_LATEXMK=0"
wsl which latexmk >NUL 2>NUL && set "HAS_WSL_LATEXMK=1"

set "HAS_WSL_UPLATEX=0"
wsl which uplatex >NUL 2>NUL && set "HAS_WSL_UPLATEX=1"

set "HAS_WSL_DVIPDFMX=0"
wsl which dvipdfmx >NUL 2>NUL && set "HAS_WSL_DVIPDFMX=1"

if "%HAS_WSL_LATEXMK%" == "1" if "%HAS_WSL_UPLATEX%" == "1" goto run_wsl_latexmk
if "%HAS_WSL_UPLATEX%" == "1" if "%HAS_WSL_DVIPDFMX%" == "1" goto run_wsl_uplatex

echo.Error: uplatex/dvipdfmx were not found on Windows or WSL. Please install TeX Live ^(uplatex, dvipdfmx, latexmk^). 1>&2
set "EXITCODE=1"
goto pdf_done

:run_latexmk_pl
echo.Compiling LaTeX to PDF with latexmk.pl...
"%PERL_EXE%" "%LATEXMK_PL%" -r latexmkjarc -pdfdvi -dvi- -ps- -interaction=nonstopmode TECS.tex
set "EXITCODE=%ERRORLEVEL%"
goto pdf_done

:run_latexmk
echo.Compiling LaTeX to PDF with latexmk...
latexmk -r latexmkjarc -pdfdvi -dvi- -ps- -interaction=nonstopmode TECS.tex
set "EXITCODE=%ERRORLEVEL%"
goto pdf_done

:run_uplatex
echo.Compiling LaTeX to PDF with uplatex ^& dvipdfmx...
uplatex -kanji=utf8 -interaction=nonstopmode TECS.tex
set "EXITCODE=%ERRORLEVEL%"
if not "%EXITCODE%" == "0" goto pdf_done
uplatex -kanji=utf8 -interaction=nonstopmode TECS.tex
set "EXITCODE=%ERRORLEVEL%"
if not "%EXITCODE%" == "0" goto pdf_done
dvipdfmx TECS.dvi
set "EXITCODE=%ERRORLEVEL%"
goto pdf_done

:run_wsl_latexmk
echo.Compiling LaTeX to PDF via WSL ^(latexmk^)...
wsl -- latexmk -r latexmkjarc -pdfdvi -dvi- -ps- -interaction=nonstopmode TECS.tex
set "EXITCODE=%ERRORLEVEL%"
goto pdf_done

:run_wsl_uplatex
echo.Compiling LaTeX to PDF via WSL ^(uplatex ^& dvipdfmx^)...
wsl -- sh -c "uplatex -kanji=utf8 -interaction=nonstopmode TECS.tex && uplatex -kanji=utf8 -interaction=nonstopmode TECS.tex && dvipdfmx TECS.dvi"
set "EXITCODE=%ERRORLEVEL%"
goto pdf_done

:pdf_done
popd
goto end

:add_path
if not exist "%~1" exit /b 0
echo ";%PATH%;" | find /I ";%~1;" >NUL 2>NUL
if errorlevel 1 set "PATH=%~1;%PATH%"
exit /b 0

:end
popd
endlocal & exit /b %EXITCODE%
