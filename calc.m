function advanced_calculator()
% ADVANCED_CALCULATOR
% A command-line advanced calculator REPL for MATLAB.
%
% Features
%   • Evaluate expressions:  2+2, sin(pi/6), (1+2i)^2, [1 2; 3 4]^2
%   • Variables:             x = 5; y = sin(x)
%   • Last answer:           ans is stored
%   • Mode:                  :deg / :rad   (trig input/output mode)
%   • History:               :history
%   • Variables list:        :vars
%   • Clear:                 :clear (vars), :clc (screen)
%   • Save/Load session:     :save mycalc.mat, :load mycalc.mat
%   • Plot:                  :plot y=sin(x) x=[0,2*pi]     or  :plot sin(x) [0,10]
%   • Solve equation:        :solve x^2-5*x+6 = 0 for x
%   • Differentiate:         :diff sin(x)^2 w.r.t x
%   • Integrate:             :int sin(x) w.r.t x [0,pi]
%   • Help:                  :help
%
% Notes
%   • If Symbolic Math Toolbox is available, :solve/:diff/:int use it.
%     Otherwise, fallbacks: fsolve (Optimization Toolbox) or numeric quadgk.
%   • Trig mode affects input interpretation via wrappers: sin, cos, tan,
%     asin, acos, atan are redefined in the workspace to honor deg/rad.
%
% Exit with Ctrl+C or by closing the command window like a barbarian.

    fprintf('Advanced MATLAB Calculator. Type :help for commands.\n');

    % Persistent session state in a struct
    state = struct();
    state.mode = 'rad';        % 'rad' or 'deg'
    state.history = strings(0,1);
    state.vars = struct();
    state.hasSymbolic = (exist('sym','file') == 2) && license('test','Symbolic_Toolbox');
    state.hasFsolve   = (exist('fsolve','file') == 2);

    % Preload some constants
    state.vars.pi  = pi;
    state.vars.tau = 2*pi;
    state.vars.e   = exp(1);
    state.vars.i   = 1i;
    state.vars.j   = 1i;

    % Run REPL
    while true
        try
            prompt = sprintf('[%s] >> ', upper(state.mode));
            line = input(prompt,'s');
            line = strtrim(line);
            if isempty(line), continue; end

            % Track history
            state.history(end+1,1) = string(line);

            % Commands start with ':'
            if startsWith(line,':')
                state = handle_command(line, state);
                continue;
            end

            % Variable assignment? e.g., x = 5
            eqPos = find_assignment_pos(line);
            if ~isempty(eqPos)
                varName = strtrim(line(1:eqPos-1));
                expr    = strtrim(line(eqPos+1:end));
                validate_varname(varName);

                % Evaluate expr with current state
                val = safe_eval(expr, state);
                state.vars.(varName) = val;
                assignin('base','ans',val);
                pretty_print(val);
                continue;
            end

            % Plain expression evaluation
            val = safe_eval(line, state);
            assignin('base','ans',val);
            pretty_print(val);

        catch ME
            fprintf(2,'Error: %s\n', ME.message);
        end
    end
end

%% Helpers

function tf = has_symbolic()
    tf = (exist('sym','file') == 2) && license('test','Symbolic_Toolbox');
end

function pos = find_assignment_pos(s)
    % Find a top-level '=' not inside brackets/parentheses
    depth = 0;
    pos = [];
    for k = 1:numel(s)
        c = s(k);
        if any(c=='([{'), depth = depth+1; end
        if any(c==')]}'), depth = depth-1; end
        if c=='=' && depth==0
            pos = k; return;
        end
    end
end

function validate_varname(name)
    if isempty(name) || ~isvarname(name)
        error('Invalid variable name: %s', name);
    end
    reserved = {':help',':vars',':history',':deg',':rad',':clear',':clc',':save',':load',':plot',':solve',':diff',':int'};
    if any(strcmpi(name,reserved))
        error('Variable name conflicts with a command.');
    end
end

function val = safe_eval(expr, state)
    % Create workspace with:
    % - variables
    % - mode-aware trig shims
    ws = state.vars;

    % Mode-aware trig
    if strcmpi(state.mode,'deg')
        ws.sin  = @(x) sin(x*pi/180);
        ws.cos  = @(x) cos(x*pi/180);
        ws.tan  = @(x) tan(x*pi/180);
        ws.asin = @(x) asin(x)*180/pi;
        ws.acos = @(x) acos(x)*180/pi;
        ws.atan = @(x) atan(x)*180/pi;
    else
        % pass-through
        ws.sin  = @sin;  ws.cos  = @cos;  ws.tan  = @tan;
        ws.asin = @asin; ws.acos = @acos; ws.atan = @atan;
    end

    % Quality-of-life funcs
    ws.ln = @log;    % natural log
    ws.log10 = @log10;
    ws.exp = @exp;
    ws.sqrt = @sqrt;
    ws.det = @det;
    ws.inv = @inv;

    % Evaluate expression in function workspace
    val = evalin_with_ws(expr, ws);
end

function out = evalin_with_ws(expr, ws)
    % Create a temporary function workspace struct -> fields become vars
    fn = fieldnames(ws);
    for k=1:numel(fn)
        assignin('caller', fn{k}, ws.(fn{k}));
    end
    % Evaluate safely
    out = eval(expr);
end

function pretty_print(val)
    if isnumeric(val) || islogical(val)
        disp(val);
    else
        try
            disp(val);
        catch
            fprintf('[result of type %s printed]\n', class(val));
        end
    end
end

function state = handle_command(line, state)
    toks = split(strtrim(line));
    cmd = lower(string(toks{1}));

    switch cmd
        case ':help'
            show_help(state);

        case ':deg'
            state.mode = 'deg';
            fprintf('Mode set to DEG.\n');

        case ':rad'
            state.mode = 'rad';
            fprintf('Mode set to RAD.\n');

        case ':vars'
            if isempty(fieldnames(state.vars))
                fprintf('(no variables)\n');
            else
                f = fieldnames(state.vars);
                for k=1:numel(f)
                    val = state.vars.(f{k});
                    sz  = size_str(val);
                    fprintf('%-16s = %s %s\n', f{k}, class(val), sz);
                end
            end

        case ':history'
            if isempty(state.history)
                fprintf('(empty)\n');
            else
                for k=1:numel(state.history)
                    fprintf('%3d  %s\n', k, state.history(k));
                end
            end

        case ':clear'
            % keep constants
            keep = {'pi','tau','e','i','j'};
            newVars = struct();
            for k=1:numel(keep)
                if isfield(state.vars,keep{k})
                    newVars.(keep{k}) = state.vars.(keep{k});
                end
            end
            state.vars = newVars;
            fprintf('Cleared variables (kept pi, tau, e, i, j).\n');

        case ':clc'
            clc;

        case ':save'
            fname = parse_arg_after(line,':save');
            if isempty(fname), fname = 'calc_session.mat'; end
            S = state; %#ok<NASGU>
            save(fname,'S');
            fprintf('Session saved to %s\n', fname);

        case ':load'
            fname = parse_arg_after(line,':load');
            if isempty(fname), fname = 'calc_session.mat'; end
            L = load(fname,'S');
            if ~isfield(L,'S'), error('Invalid session file.'); end
            state = L.S;
            fprintf('Session loaded from %s\n', fname);

        case ':plot'
            handle_plot(line, state);

        case ':solve'
            state = handle_solve(line, state);

        case ':diff'
            handle_diff(line, state);

        case ':int'
            handle_int(line, state);

        otherwise
            error('Unknown command. Type :help');
    end
end

function show_help(state)
    fprintf('\nCommands:\n');
    fprintf('  :help                 Show this help\n');
    fprintf('  :deg / :rad           Set trig mode for input/output\n');
    fprintf('  :vars                 List variables\n');
    fprintf('  :history              Show input history\n');
    fprintf('  :clear                Clear variables (keeps pi,tau,e,i,j)\n');
    fprintf('  :clc                  Clear screen\n');
    fprintf('  :save [file]          Save session to MAT file\n');
    fprintf('  :load [file]          Load session from MAT file\n');
    fprintf('  :plot <expr> [a,b]    Quick plot vs x, e.g. ":plot sin(x) [0,2*pi]"\n');
    fprintf('  :solve <expr>=0 for <var>   Solve equation\n');
    fprintf('  :diff  <expr> w.r.t <var>   Differentiate\n');
    fprintf('  :int   <expr> w.r.t <var> [a,b]   Integrate (def/indef)\n');
    fprintf('\nSymbolic available: %s\n', tern(state.hasSymbolic,'YES','NO'));
end

function s = size_str(v)
    sz = size(v);
    if numel(sz)==2
        s = sprintf('[%dx%d]', sz(1), sz(2));
    else
        s = mat2str(sz);
    end
end

function out = tern(cond,a,b)
    if cond, out=a; else, out=b; end
end

function arg = parse_arg_after(line, key)
    % returns the substring after key, trimmed
    idx = strfind(line, key);
    if isempty(idx)
        arg = "";
    else
        arg = strtrim(string(line(idx(1)+strlength(key):end)));
    end
end

function handle_plot(line, state)
    % Syntax: :plot y=expr x=[a,b]
    % or     :plot expr [a,b]
    % Extract expr and range
    expr = "";
    range = [0, 10];
    line = erase(line,':plot');
    line = strtrim(line);

    % Try patterns
    tokens = regexp(line,'y\s*=\s*([^\[]+)\s*\[([^\]]+)\]','tokens','once');
    if isempty(tokens)
        tokens = regexp(line,'^([^\[]+)\s*\[([^\]]+)\]','tokens','once');
    end
    if ~isempty(tokens)
        expr = strtrim(tokens{1});
        ab   = strtrim(tokens{2});
        nums = sscanf(ab,'%f,%f');
        if numel(nums)==2
            range = [nums(1) nums(2)];
        else
            error('Range must be [a,b]');
        end
    else
        % Maybe only expr
        tokens = regexp(line,'y\s*=\s*(.+)$','tokens','once');
        if isempty(tokens)
            expr = strtrim(line);
        else
            expr = strtrim(tokens{1});
        end
    end

    if expr == ""
        error('Usage: :plot y=sin(x) [0,2*pi]');
    end

    % Build function handle f(x)
    f = make_fx(expr, state);

    % Plot
    x = linspace(range(1),range(2),1000);
    y = arrayfun(f,x);
    figure; plot(x,y,'LineWidth',1.5); grid on;
    xlabel('x'); ylabel(expr);
    title(['y = ', expr]);
end

function f = make_fx(expr, state)
    % Create an x-aware function handle that respects mode and variables
    function y = f_inner(x)
        ws = state.vars;
        ws.x = x;
        if strcmpi(state.mode,'deg')
            ws.sin  = @(t) sin(t*pi/180);
            ws.cos  = @(t) cos(t*pi/180);
            ws.tan  = @(t) tan(t*pi/180);
            ws.asin = @(t) asin(t)*180/pi;
            ws.acos = @(t) acos(t)*180/pi;
            ws.atan = @(t) atan(t)*180/pi;
        else
            ws.sin  = @sin;  ws.cos  = @cos;  ws.tan  = @tan;
            ws.asin = @asin; ws.acos = @acos; ws.atan = @atan;
        end
        y = evalin_with_ws(expr, ws);
    end
    f = @f_inner;
end

function state = handle_solve(line, state)
    % :solve expr = 0 for x
    tok = regexp(line,':solve\s+(.+?)\s*=\s*0\s+for\s+([A-Za-z_]\w*)','tokens','once');
    if isempty(tok), error('Usage: :solve <expr>=0 for <var>'); end
    expr = tok{1};
    var  = tok{2};

    if state.hasSymbolic
        syms(sym(var));
        f = str2sym(expr);
        sol = solve(f == 0, sym(var), 'MaxDegree', 4);
        assignin('base','ans',sol);
        disp(sol);
    else
        if ~state.hasFsolve
            error('No Symbolic or Optimization toolboxes available for solving.');
        end
        % numeric solve near 0 with fsolve
        fhandle = @(x) double(safe_eval(strrep(expr, var, sprintf('(%g)', x)), state));
        options = optimoptions('fsolve','Display','none');
        x0list = [-10 -5 -1 0 1 5 10];
        sols = [];
        for x0 = x0list
            try
                r = fsolve(fhandle,x0,options);
                if isfinite(r)
                    if isempty(sols) || all(abs(sols - r) > 1e-6)
                        sols(end+1) = r; %#ok<AGROW>
                    end
                end
            catch
            end
        end
        sols = sort(unique(round(sols,10)));
        assignin('base','ans',sols);
        disp(sols);
    end
end

function handle_diff(line, state)
    % :diff expr w.r.t var
    tok = regexp(line,':diff\s+(.+?)\s+w\.r\.t\s+([A-Za-z_]\w*)','tokens','once');
    if isempty(tok), error('Usage: :diff <expr> w.r.t <var>'); end
    expr = tok{1}; var = tok{2};

    if state.hasSymbolic
        syms(sym(var));
        d = diff(str2sym(expr), sym(var));
        assignin('base','ans',d);
        disp(d);
    else
        % numeric derivative at x using central difference if user set x
        if ~isfield(state.vars,'x')
            error('Numeric diff fallback needs a numeric x in workspace.');
        end
        f = make_fx(expr, state);
        x0 = state.vars.x;
        h = 1e-6;
        d = (f(x0+h)-f(x0-h)) / (2*h);
        assignin('base','ans',d);
        disp(d);
    end
end

function handle_int(line, state)
    % :int expr w.r.t var [a,b]   or indefinite if no [a,b]
    tokDef = regexp(line,':int\s+(.+?)\s+w\.r\.t\s+([A-Za-z_]\w*)\s*\[([^\]]+)\]','tokens','once');
    tokInd = regexp(line,':int\s+(.+?)\s+w\.r\.t\s+([A-Za-z_]\w*)$','tokens','once');

    if ~isempty(tokDef)
        expr = tokDef{1}; var = tokDef{2};
        ab = sscanf(tokDef{3},'%f,%f');
        if numel(ab)~=2, error('Range must be [a,b]'); end
        a = ab(1); b = ab(2);
        if state.hasSymbolic
            syms(sym(var));
            F = int(str2sym(expr), sym(var), a, b);
            assignin('base','ans',F);
            disp(F);
        else
            f = make_fx(expr, state);
            % Temporarily force radian behavior inside make_fx based on state
            I = integral(@(x) arrayfun(f,x), a, b, 'RelTol',1e-9,'AbsTol',1e-12);
            assignin('base','ans',I);
            disp(I);
        end
    elseif ~isempty(tokInd)
        expr = tokInd{1}; var = tokInd{2};
        if state.hasSymbolic
            syms(sym(var));
            F = int(str2sym(expr), sym(var));
            assignin('base','ans',F);
            disp(F);
        else
            error('Indefinite integral requires Symbolic Math Toolbox.');
        end
    else
        error('Usage: :int <expr> w.r.t <var> [a,b]');
    end
end
