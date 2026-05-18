# cylee_Task: 커패시터 최적 배치 프로젝트 마스터플랜 및 가이드

이 문서는 IEEE 33-Bus 시스템에서 GA(유전 알고리즘)와 PSO(입자 군집 최적화)를 활용하여 분로 커패시터의 최적 위치와 용량을 찾기 위한 마스터플랜과 목적 함수 및 알고리즘 구현/비교 가이드를 정리한 내용입니다.

---

## 📊 커패시터 위치 및 용량 최적화 프로젝트 마스터플랜

### Step 1. C값(용량 규격) 매핑 함수 구현 (`.m` 파일)
* **목적:** 알고리즘이 탐색하는 연속적인 숫자나 인덱스를 실제 전력 계통에 사용할 수 있는 표준 커패시터 용량 규격으로 변환합니다.
* **구현 내용:**
* 예를 들어 표준 규격 리스트가 `C_list = [0, 300, 600, 900, 1200] (kVAR)` 일 때, 알고리즘이 인덱스 `3`을 던지면 `600 kVAR`로 매핑해주는 독립된 함수(`convert_Q.m`)를 작성합니다.

### Step 2. 목적 함수(Objective Function) 수학적 정의
* **목적:** 최소화해야 할 총비용(Total Cost)과 제약 조건을 AI가 계산할 수 있도록 수식화합니다.
* **구현 내용:**
* **목적식:** $\text{Total Cost} = \sum (\text{설치 고정비} + \text{용량별 단가}) + \text{Penalty}$
* **제약 조건:** 전 모선의 전압($V_i$)이 $0.9 \le V_i \le 1.05 \text{ [p.u.]}$ 이내여야 함.
* **패널티:** 탐색 중 전압 범위를 단 하나라도 벗어나는 조류계산 결과가 나오면, 해당 해에는 극단적으로 큰 패널티 값($10^8$)을 부여하여 알고리즘에서 자동 탈락하도록 설계합니다.

### Step 3. Newton-Raphson 조류계산 기본 코드 작성 및 검증
* **목적:** 커패시터 위치와 용량이 입력되었을 때, 계통의 정확한 전압 상태를 계산해 낼 무기를 만듭니다.
* **구현 내용:**
* IEEE 33모선의 선로 데이터(R, X)와 부하 데이터(P, Q)를 기반으로 Newton-Raphson 야코비안(Jacobian) 행렬을 구성하고 전압을 구하는 코드를 짭니다.
* **Baseline 검증:** 커패시터가 없을 때(`Q=0`) 코드를 돌려, 논문에 나오는 IEEE 33모선의 기본 전압 결과와 완벽히 일치하는지 먼저 확인합니다. (이 기틀이 탄탄해야 다음 단계로 갈 수 있습니다.)

### Step 4. 최적화 알고리즘(GA, PSO) 선정 및 프레임워크 연동
* **목적:** 매트랩 내장 함수인 `ga`와 `particleswarm`을 Step 3의 조류계산 코드와 결합합니다.
* **구현 내용:**
* **GA (`ga`):** 위치(이산 변수)와 용량을 정수 제약 조건(`intcon`)을 활용하여 동시에 탐색하도록 세팅합니다.
* **PSO (`particleswarm`):** 연속 변수로 탐색하되, 목적 함수 내부에서 반올림(Rounding) 기법을 사용하여 이산 변수처럼 다루도록 우회 연동합니다.
* **루프 구조:** [알고리즘 변수 생성] $\rightarrow$ [Newton-Raphson 조류계산] $\rightarrow$ [전압 검증 및 비용 계산] $\rightarrow$ [알고리즘 피드백 및 다음 세대 탐색]

### Step 5. 알고리즘 하이퍼파라미터 튜닝
* **목적:** 알고리즘이 33모선이라는 방대한 탐색 공간에서 미궁(지역 최적해, Local Optima)에 빠지지 않고 정답에 수렴하도록 최적의 세팅을 찾습니다.
* **구현 내용:**
* GA의 개체 수(`PopulationSize`), 교차율(`CrossoverFraction`) 변경해보기
* PSO의 파티클 수(`SwarmSize`), 관성 계수 조절해보기
* 전압 제약 조건을 깨지 않으면서 비용이 가장 안정적으로 최소화되는 최적의 파라미터 조합을 도출합니다.

### Step 6. 알고리즘 성능 비교 분석 및 시각화 (보고서 작성)
* **목적:** GA와 PSO의 결과를 다각도로 비교하여 팀 프로젝트의 고도화와 신뢰성을 증명합니다.
* **비교 및 시각화 포인트:**
1. **수렴 곡선(Convergence Curve):** 세대(Iteration)가 지남에 따라 GA와 PSO 중 어떤 것이 더 빠르게 최소 비용을 찾아가는지 그래프로 비교.
2. **전압 프로파일(Voltage Profile):** 커패시터 설치 전(초기 상태)과 설치 후(GA 결과, PSO 결과)의 33개 모선 전압 분포를 하나의 그래프에 겹쳐 그려 전압이 0.9~1.05 이내로 이쁘게 개선된 모습을 시각화.
3. **연산 시간 및 효율성:** `tic`/`toc`를 이용해 두 알고리즘이 최종 해를 찾는 데 걸린 연산 시간(Computation Time) 비교.

---

## 🛠 세부 구현 템플릿 및 가이드

### 1. 통합 목적 함수 (Objective Function) 매트랩 템플릿

33개 모선 전체(Slack 제외 32개)에 대해 용량 값을 직접 제어한다고 가정할 때의 목적 함수 구조입니다. 이 함수는 GA와 PSO 모두에서 공통으로 호출됩니다.

```matlab
function total_cost = Objective_Function(x)
    % x: 1x32 배열 (Bus 2 ~ Bus 33의 상태를 나타냄)
    % * 주의: x는 알고리즘에 따라 [0, 300, 600] 등의 실제 값일 수도 있고, 
    %         [1, 2, 3]과 같은 리스트 인덱스일 수도 있습니다.

    %% [1] 환경 및 제약 조건 파라미터 세팅
    penalty_value = 1e8;         % 위반 시 극한의 패널티 부여
    max_install_count = 5;       % 총 설치 개수 제한 (예: 5곳 이하)
    
    % (예시) 이산 변수 리스트 맵핑 (x가 1,2,3,4 인덱스로 들어왔을 경우)
    cap_list = [0, 300, 600, 900, 1200]; % 0은 미설치
    
    %% [2] 변수 변환 및 설치 개수 제한 체크
    % 만약 x가 연속형 실수라면(PSO), 가장 가까운 정수로 먼저 변환합니다.
    x_idx = round(x); 
    actual_kVAR = cap_list(x_idx); % 실제 kVAR 용량 추출
    
    % 0보다 큰 용량이 설치된 곳의 개수 파악
    installed_mask = (actual_kVAR > 0);
    install_count = sum(installed_mask);
    
    % 제약 조건 1: 설치 개수 위반 체크
    if install_count > max_install_count
        total_cost = penalty_value;
        return; % 더 이상 진행할 필요 없이 즉시 탈락
    end
    
    %% [3] 전력 조류 계산 (Power Flow) 수행
    % actual_kVAR 배열을 입력으로 넣어 전체 버스의 전압을 리턴받는 함수 호출
    % (Simulink보다는 Newton-Raphson/Backward Sweep 등 MATLAB 자체 구현 코드 권장)
    V_bus_pu = run_load_flow(actual_kVAR); % (사용자가 구현할 조류계산 함수명)
    
    %% [4] 전압 제약 조건 체크
    min_V = min(V_bus_pu);
    max_V = max(V_bus_pu);
    
    % 제약 조건 2: 전압 0.9 ~ 1.05 p.u. 범위 체크
    if min_V < 0.90 || max_V > 1.05
        total_cost = penalty_value;
        return; % 패널티 부과 후 즉시 탈락
    end
    
    %% [5] 목적 함수(비용) 계산 (제약을 모두 통과한 살아남은 개체)
    % 설치된 커패시터에 대해서만 C(D) = 0.000375D^2 - 0.304D + 678 계산
    D = actual_kVAR(installed_mask); % 설치된 kVAR 값들만 추출
    cost_per_bus = 0.000375 .* (D.^2) - 0.304 .* D + 678;
    
    total_cost = sum(cost_per_bus);
end
```

### 2. GA와 PSO의 이산 변수(Discrete) 매핑 가이드

**"커패시터 규격(예: 0, 300, 600...)이 정해져 있는 이산성"**을 어떻게 처리하고 두 알고리즘을 공정하게 비교할 것인가에 대한 가이드입니다.

#### A. 유전 알고리즘 (GA) 세팅법
GA는 기본적으로 혼합 정수 최적화(Mixed Integer Optimization)를 지원합니다.
*   변수 `x`를 `cap_list`의 **인덱스 번호(1, 2, 3, 4...)**로 취급합니다.
*   **MATLAB 적용법**:
    ```matlab
    nvars = 32; % Bus 2~33
    intcon = 1:nvars; % 모든 변수를 무조건 정수(Integer)로 탐색하도록 강제
    lb = ones(1, nvars); % 최소 인덱스: 1 (즉, cap_list(1) = 0 kVAR)
    ub = length(cap_list) * ones(1, nvars); % 최대 인덱스
    
    % ga 실행
    [x_opt, fval] = ga(@Objective_Function, nvars, [],[],[],[], lb, ub, [], intcon);
    ```

#### B. 입자 군집 최적화 (PSO) 우회 세팅법
PSO는 실수형으로 탐색하므로 `intcon` 옵션이 없습니다. 목적함수 입구에서 **라운딩 기법(Rounding)**을 적용하여 강제로 이산화합니다.
*   PSO도 GA와 마찬가지로 `x`를 인덱스의 범위로 설정하되, 반올림을 고려하여 실수 범위를 설정합니다.
*   **MATLAB 적용법**:
    ```matlab
    nvars = 32;
    lb = ones(1, nvars);
    ub = length(cap_list) * ones(1, nvars) + 0.49; % 반올림을 고려한 실수 상한선
    
    % 목적 함수 내부에 이미 `x_idx = round(x)`가 있으므로 자연스럽게 정수 인덱스로 변환됨.
    [x_opt, fval] = particleswarm(@Objective_Function, nvars, lb, ub);
    ```
