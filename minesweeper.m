%% Minesweeper for MATLAB, by Nathan Hobbs 2026
%
%   This is my third attempt at cloning Minesweeper in MATLAB.
%       I found that with my last attempt, the most inefficient part of the code
%       was managing an entire grid of buttons. In this project, I instead used a
%       texture dictionary and stitched the pictures together with imshow().
%
%       I also figured out how to operate fig.UserData so I can reference and
%       directly modify the game state without roundabout scanning methods.
%
%       Optimizations were also made. I vectorized the algorithm that clears
%       regions of 0's. Although it's not the best possible method, I would use
%       the first 0 as a seed, and use imdilate() to iteratively expand the
%       mask until it takes up the entire region of 0's. Where my original scalar
%       algorithm took around 5 milliseconds, this morphological reconstruction
%       method operates in sub-millisecond time.
%       Previously scanned 0's get marked as 11's, which look the same as 0's but
%       are ignored by the algorithm.
%
%   No code was generated with AI.

%% Clarifying comments:
%   atlas (dict): A list of the icons for all cell types.
%        -1:    Mine
%         0:    Empty space
%       1-8:    # of neighboring mines
%         9:    Covered cell
%        10:    Flagged cell
%        11:    Empty space that has been previously scanned by the flood fill algorithm (for optimization)
%
%   barAtlas (dict): A list of icons for all info bar decorations.
%        -4:    Empty bar (Left)
%        -3:    Empty bar (Middle)
%        -2:    Empty bar (Right)
%        -1:    Number display (blank)
%       0-9:    Number display (0-9)
%        10:    Number display (negative sign)
%        11:    Logo (note: spans two spaces; 15x30)
%        12:    Empty bar (7px wide)    <-- Created to center the logo icon when W is odd
%        13:    Empty bar (8px wide)    <-- Created to center the logo icon when W is odd

%%
close;clear;clc

atlas = dictionary([-1 0 1 2 3 4 5 6 7 8 9 10 11],{imread("icons\mine.png") imread("icons\0.png") imread("icons\1.png") imread("icons\2.png") imread("icons\3.png") imread("icons\4.png") imread("icons\5.png") imread("icons\6.png") imread("icons\7.png") imread("icons\8.png") imread("icons\cell.png") imread("icons\flag.png") imread("icons\0.png")});
barAtlas = dictionary([-4,-3,-2,-1,0,1,2,3,4,5,6,7,8,9,10,11,12,13],{imread("icons\leftBar.png") imread("icons\middleBar.png") imread("icons\highBar.png") imread("icons\nanBar.png") imread("icons\0Bar.png") imread("icons\1Bar.png") imread("icons\2Bar.png") imread("icons\3Bar.png") imread("icons\4Bar.png") imread("icons\5Bar.png") imread("icons\6Bar.png") imread("icons\7Bar.png") imread("icons\8Bar.png") imread("icons\9Bar.png") imread("icons\negBar.png") imread("icons\logoBar.png") imread("icons\7pxmiddleBar.png") imread("icons\8pxmiddleBar.png")});

H = 16;
W = 16;
MINES = round(W*H*.16);

if H<2
    error('Board height must be at least 2.')
elseif W<8
    error('Board width must be at least 8.')
end

if W==8 && W*H > 99
    error('Board too tall for display.')
end

boardImg = atlas(9*ones(H,W));        
boardImg = cell2mat(boardImg);   

barIm = barAtlas([-4 -1 -1 -1 -3*ones(1,W-5) -2]);
barIm = cell2mat(barIm);

boardImg = [boardImg; barIm];

fig = figure('WindowStyle','normal','MenuBar','none','ToolBar','none','Color',[0 0 0],'Units','pixels');
ax = axes(fig);

board = zeros(H,W);
gameBoard = 9*ones(H,W);

hImg = imshow(boardImg,'Border','tight');

fig.Position = [300 200 700*(W/(H+2)) 700];

function board2Img(hImg,atlas,board)
    fig = hImg.Parent.Parent;
    time = fig.UserData.Time;
    barAtlas = fig.UserData.BarAtlas;
    W = fig.UserData.W;
    flags = fig.UserData.Mines - fig.UserData.Flags;

    timeOnes = mod(time,10);
    timeTens = mod(floor(time/10),10);
    timeHund = mod(floor(time/100),10);

    if flags>=0
        flagOnes = mod(flags,10);
        flagTens = mod(floor(flags/10),10);
        flagHund = mod(floor(flags/100),10);
    else
        flagOnes = -flags;
        flagTens = 10;
        flagHund = -1;
    end
    
    im = atlas(board);
    im = cell2mat(im);
    
    if W>=10
        if rem(W,2)==0
            barIm = barAtlas([-4 timeHund timeTens timeOnes -3*ones(1,W/2-5) 11 -3*ones(1,W/2-5) flagHund flagTens flagOnes -2]);
        else
            barIm = barAtlas([-4 timeHund timeTens timeOnes -3*ones(1,ceil(W/2)-6) 12 11 13 -3*ones(1,ceil(W/2)-6) flagHund flagTens flagOnes -2]);
        end
    elseif W==9
        barIm = barAtlas([-4 timeHund timeTens timeOnes -3 flagHund flagTens flagOnes -2]);
    elseif W==8
        barIm = barAtlas([-4 timeHund timeTens timeOnes -3 flagTens flagOnes -2]);
    end
    barIm = cell2mat(barIm);

    im = [im; barIm];

    hImg.CData = im;
end

function neighbors = getNeighbors(M,i,j)
    [rows,cols] = safeIndices(M,i,j);
    neighbors = M(rows,cols);
end

function [rows,cols] = safeIndices(M,i,j)       % clamps neighboring rows/cols to be within bounds of matrix
    [H,W] = size(M);
    rows = max(i-1,1) : min(H,i+1);
    cols = max(j-1,1) : min(W,j+1);
end

function updateInfo(fig)
    mines = fig.UserData.Mines;
    flags = fig.UserData.Flags;
    time = fig.UserData.Time;
    text = ['Mines: ',num2str(mines),'   Flags: ',num2str(flags),'   Time: ',num2str(time)];
    %xlabel(text,'FontSize',18,'FontName','FixedWidth','FontWeight','bold')     <-- made obsolete after implementing bottom bar
end

for n=1:MINES
    i = randi(H);
    j = randi(W);
    while board(i,j)==-1
        i = randi(H);
        j = randi(W);
    end
    board(i,j) = -1;
end

for i=1:H
    for j=1:W
        if board(i,j)~=-1
            neighbors = getNeighbors(board,i,j);
            minesNear = sum(sum(neighbors==-1));
            board(i,j) = minesNear;
        end
    end
end

[A,B] = find(board==0);
starter = randi(numel(A));
starterCirc = viscircles([(8+(B(starter)-1)*15) (8+(A(starter)-1)*15)],5);
set(findobj(starterCirc, '-property', 'PickableParts'), 'PickableParts', 'none');

set(hImg, 'ButtonDownFcn', @(src, event) getImageClick(src,ax,fig));

fig.UserData = struct('Name','GameData','Board',board,'GameBoard',gameBoard,'Atlas',atlas,'Start',starterCirc, ...
    'W',W,'H',H,'Time',0,'Mines',MINES,'Flags',0,'Lost',false,'Started',false,'BarAtlas',barAtlas);

board2Img(hImg,atlas,gameBoard)
updateInfo(fig)

function getImageClick(src,ax,fig)
    clickType = get(fig, 'SelectionType');

    cp = get(ax, 'CurrentPoint');
    y = ceil(round(cp(1,1))/15);
    x = ceil(round(cp(1,2))/15);

    if x>fig.UserData.H
        return
    end

    atlas = fig.UserData.Atlas;
    board = fig.UserData.Board;
    gameBoard = fig.UserData.GameBoard;

    fig.UserData.Started = true;
    
    switch clickType
        case 'normal'       % left click
            if isvalid(fig.UserData.Start)
                delete(fig.UserData.Start);
            end
            if gameBoard(x,y) == 10
                return
            end

            if gameBoard(x,y) == 9
                gameBoard(x,y) = board(x,y);

                fig.UserData.GameBoard = gameBoard;
                board2Img(src,atlas,gameBoard)
            end

            if board(x,y) == -1
                [A,B] = find(board==-1);
                fig.UserData.Lost = true;
                for n=randperm(numel(A))
                    gameBoard(A(n),B(n)) = -1;
                    fig.UserData.GameBoard = gameBoard;
                    board2Img(src,atlas,gameBoard);
                    pause(.01)
                end
                
            end

            if 1<=gameBoard(x,y) && gameBoard(x,y)<=8   % player is attempting chord
                center = gameBoard(x,y);
                neighbors = getNeighbors(gameBoard,x,y);
                boardNB = getNeighbors(board,x,y);
                if sum(sum(neighbors==10)) == center    % chord is valid
                    [rows,cols] = safeIndices(gameBoard,x,y);
                    neighbors(neighbors==9) = boardNB(neighbors==9);
                    gameBoard(rows,cols) = neighbors;
                    fig.UserData.GameBoard = gameBoard;
                    board2Img(src,atlas,gameBoard)

                    if numel(find(boardNB(neighbors~=10)==-1))>0        % checking if the chord was a blunder
                        [A,B] = find(board==-1);
                        fig.UserData.Lost = true;
                        for n=randperm(numel(A))
                            gameBoard(A(n),B(n)) = -1;
                            fig.UserData.GameBoard = gameBoard;
                            board2Img(src,atlas,gameBoard);
                            pause(.01)
                        end
                    end

                end
            end

            if numel(find(gameBoard==0))>0
                lastMask = zeros(fig.UserData.H,fig.UserData.W);
                kern = strel('square',3);
                for n=1:100
                    mask = (gameBoard==0);      % uses imdilate() to repeatedly expand the empty space of 0's
                    mask = ((imdilate(mask,kern) - (gameBoard==0)) & (gameBoard ~= 10) );
                    gameBoard(mask==1) = board(mask==1);
                    if mask==lastMask
                        gameBoard(gameBoard==0) = 11;
                        fig.UserData.GameBoard = gameBoard;
                        board2Img(src,atlas,gameBoard)
                        break
                    end
                    lastMask=mask;
                end
            end

            covered = sum(sum(gameBoard==9));
            if covered == fig.UserData.Mines - fig.UserData.Flags
                [A,B] = find(gameBoard==9);
                for n=1:numel(A)
                    gameBoard(A(n),B(n)) = 10;
                end
                fig.UserData.GameBoard = gameBoard;
                fig.UserData.Flags = fig.UserData.Mines;
                board2Img(src,atlas,gameBoard)
                updateInfo(fig)
            end
    
                            % right click
        case 'alt'
            if gameBoard(x,y)==9
                gameBoard(x,y)=10;
                fig.UserData.GameBoard = gameBoard;
                fig.UserData.Flags = fig.UserData.Flags + 1;
                board2Img(src,atlas,gameBoard);
                updateInfo(fig);
            elseif gameBoard(x,y)==10
                gameBoard(x,y)=9;
                fig.UserData.GameBoard = gameBoard;
                fig.UserData.Flags = fig.UserData.Flags - 1;
                board2Img(src,atlas,gameBoard);
                updateInfo(fig);
            end
    
    end
end

while 1
    if ~isvalid(fig)
        break
    end
    if fig.UserData.Mines == fig.UserData.Flags
        [A,B] = find(fig.UserData.GameBoard==10);
        solved = true;
        for n=1:numel(A)
            if fig.UserData.Board(A(n),B(n)) ~= -1
                solved = false;
            end
        end
        if solved
            break
        end
    end
    if fig.UserData.Lost
        break
    end
    if fig.UserData.Started
        fig.UserData.Time = fig.UserData.Time + 1;
        board2Img(hImg,atlas,fig.UserData.GameBoard);
        updateInfo(fig);
    end
    pause(1);
end