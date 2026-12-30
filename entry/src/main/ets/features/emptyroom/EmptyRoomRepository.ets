import { ApiPaths } from '../../core/config/ApiConfig';
import { HttpClient } from '../../core/network/HttpClient';

export interface BuildingOption {
  code: string;
  label: string;
}

export interface SectionOption {
  code: string;
  label: string;
}

export interface FloorRoomGroup {
  floorLabel: string;
  floorOrder: number;
  rooms: string[];
}

export interface BuildingRoomRow {
  buildCode: string;
  buildLabel: string;
  rooms: string[];
  failed: boolean;
  errorMessage: string;
}

export const BUILDING_OPTIONS: BuildingOption[] = [
  { code: '2', label: '二教' },
  { code: '3', label: '三教' },
  { code: '4', label: '四教' },
  { code: '5', label: '五教' },
  { code: '8', label: '八教' }
];

export const SECTION_OPTIONS: SectionOption[] = [
  { code: '0', label: '1-2节' },
  { code: '1', label: '3-4节' },
  { code: '2', label: '5-6节' },
  { code: '3', label: '7-8节' },
  { code: '4', label: '9-10节' },
  { code: '5', label: '11-12节' }
];

/**
 * 空教室查询仓库（对接 POST /magipoke-jwzx/roomEmpty）
 */
export class EmptyRoomRepository {
  private static instance: EmptyRoomRepository | null = null;

  static getInstance(): EmptyRoomRepository {
    if (EmptyRoomRepository.instance === null) {
      EmptyRoomRepository.instance = new EmptyRoomRepository();
    }
    return EmptyRoomRepository.instance;
  }

  /**
   * 查询多个节次均为空闲的教室（多节次取交集）
   */
  async fetchEmptyRooms(
    week: number,
    weekday: number,
    buildNum: string,
    sectionCodes: string[]
  ): Promise<string[]> {
    if (sectionCodes.length === 0) {
      return [];
    }

    let intersection: string[] | null = null;
    for (let i: number = 0; i < sectionCodes.length; i++) {
      const form: Record<string, string> = {
        'weekDayNum': `${weekday}`,
        'sectionNum': sectionCodes[i],
        'buildNum': buildNum,
        'week': `${week}`
      };
      const list: string[] = await HttpClient.getInstance().postForm<string[]>(
        ApiPaths.EMPTY_ROOM,
        form,
        true
      );
      const current: string[] = Array.isArray(list) ? list : [];
      if (intersection === null) {
        intersection = current.slice();
      } else {
        const nextSet: Set<string> = new Set<string>(current);
        const next: string[] = [];
        for (let j: number = 0; j < intersection.length; j++) {
          if (nextSet.has(intersection[j])) {
            next.push(intersection[j]);
          }
        }
        intersection = next;
      }
    }

    const result: string[] = intersection !== null ? intersection : [];
    result.sort((a: string, b: string) => a.localeCompare(b));
    return result;
  }

  getBuildingLabel(code: string): string {
    for (let i: number = 0; i < BUILDING_OPTIONS.length; i++) {
      if (BUILDING_OPTIONS[i].code === code) {
        return BUILDING_OPTIONS[i].label;
      }
    }
    return `${code}教`;
  }

  /**
   * 按多栋教学楼批量查询空教室，保留教学楼顺序，并区分单栋查询失败与无空教室
   */
  async fetchEmptyRoomsByBuildings(
    week: number,
    weekday: number,
    buildCodes: string[],
    sectionCodes: string[]
  ): Promise<BuildingRoomRow[]> {
    const rows: BuildingRoomRow[] = [];
    for (let i: number = 0; i < buildCodes.length; i++) {
      const code: string = buildCodes[i];
      try {
        const rooms: string[] = await this.fetchEmptyRooms(week, weekday, code, sectionCodes);
        rows.push({
          buildCode: code,
          buildLabel: this.getBuildingLabel(code),
          rooms: rooms,
          failed: false,
          errorMessage: ''
        });
      } catch (err) {
        const msg: string = err instanceof Error ? err.message : '网络或接口异常';
        rows.push({
          buildCode: code,
          buildLabel: this.getBuildingLabel(code),
          rooms: [],
          failed: true,
          errorMessage: msg
        });
      }
    }
    return rows;
  }

  /**
   * 按楼层分组（如 3201 -> 2楼）
   */
  groupByFloor(rooms: string[]): FloorRoomGroup[] {
    const map: Map<number, string[]> = new Map<number, string[]>();
    for (let i: number = 0; i < rooms.length; i++) {
      const room: string = rooms[i].trim();
      if (room.length === 0) {
        continue;
      }
      let floor: number = 0;
      if (room.length >= 4) {
        const parsed: number = parseInt(room.charAt(1), 10);
        if (!isNaN(parsed) && parsed > 0) {
          floor = parsed;
        }
      } else if (room.length === 3) {
        const parsed: number = parseInt(room.charAt(0), 10);
        if (!isNaN(parsed) && parsed > 0) {
          floor = parsed;
        }
      }
      const existing: string[] | undefined = map.get(floor);
      if (existing !== undefined) {
        existing.push(room);
      } else {
        map.set(floor, [room]);
      }
    }

    const groups: FloorRoomGroup[] = [];
    map.forEach((list: string[], floor: number) => {
      groups.push({
        floorLabel: floor > 0 ? `${floor} 楼` : '其他',
        floorOrder: floor > 0 ? floor : 99,
        rooms: list
      });
    });
    groups.sort((a: FloorRoomGroup, b: FloorRoomGroup) => a.floorOrder - b.floorOrder);
    return groups;
  }
}
